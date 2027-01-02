# frozen_string_literal: true

require 'json'
require 'tmpdir'
require_relative '../../support/fake_model_server'

RSpec.describe Puri::Setup::Checks do
  # @param folder [String] the documents'
  # @param sandboxed [Boolean]
  # @return [Puri::Setup::Checks]
  def checks(folder, sandboxed:)
    raw = JSON.parse(File.read(Puri::Core::Config::EXAMPLE)).merge('documents' => { 'folder' => folder })
    described_class.new(Puri::Core::Config.from_h(raw), sandboxed:)
  end

  describe 'models' do
    # @param server [FakeModelServer] closed afterwards
    # @param names [Array<String>] the config's models on it
    # @return [Array<Array(String, String)>] each check's state and text
    def found(server, *names)
      raw = { servers: [{ id: 's1', url: server.url }], models: names.map { { server: 's1', model: _1 } },
              thunderbird: { enabled: false } }
      config = Puri::Core::Config.from_h(JSON.parse(JSON.generate(raw)))
      described_class.new(config, sandboxed: true).run(:models).map { [_1.state, _1.text] }
    ensure
      server.close
    end

    it 'asks a server for each model the config names on it, once' do
      server = FakeModelServer.new(FakeModelServer.router('Ornith-1.5', 'Qwen3.5-4B'))
      here, gone = found(server, 'Ornith-1.5', 'Gone-1')
      assert_equal ['done', "The model, Ornith-1.5, on #{server.url}"], here
      assert_equal ['todo', "The model's server, #{server.url}, has no Gone-1, only Ornith-1.5, Qwen3.5-4B; " \
                            "Puri's settings name it."], gone
      assert_equal ['/v1/models', '/props'], server.requests, 'asked once for both'
    end

    it 'says when the server runs another model than the config names' do
      state, text = found(FakeModelServer.new(FakeModelServer.single('Ornith-1.5-35B-A3B-Q4_K_M.gguf')), 'Qwen4').first
      assert_equal 'note', state
      assert_includes text, 'runs only Ornith-1.5-35B-A3B-Q4_K_M.gguf, and answers with it, not with Qwen4'
    end

    it 'says when the server wants a key, or nothing answers, and where to read on' do
      state, text = found(FakeModelServer.new(FakeModelServer.single('Qwen4'), key: 'k3y'), 'Qwen4').first
      assert_equal 'todo', state
      assert_includes text, 'for its models: it wants a key'
      stopped = FakeModelServer.new('').tap(&:close)
      def stopped.close = nil
      state, text = found(stopped, 'Qwen4').first
      assert_equal 'todo', state
      assert_includes text, "Puri can't ask the model's server, #{stopped.url}, for its models: connection refused. " \
                            'https://puri-ai.de/server.html says how to run one'
    end
  end

  describe 'mail' do
    # @yieldparam fake [ThunderbirdDesktop::Testing::FakeProfile] with an account, and an empty index
    # @yieldparam check [Proc] the mail index's check on it
    # @yieldparam calendars [Proc] the checks after that one, its calendars'
    # @return [void]
    def with_profile
      Dir.mktmpdir('puri-checks') do |home|
        fake = ThunderbirdDesktop::Testing::FakeProfile.new(File.join(home, 'p.default-release'))
        raw = JSON.parse(File.read(Puri::Core::Config::EXAMPLE))
                  .merge('thunderbird' => { 'enabled' => true, 'profile_dir' => fake.profile.dir },
                         'documents' => { 'folder' => home })
        checks = described_class.new(Puri::Core::Config.from_h(raw),
                                     env: { 'XDG_CACHE_HOME' => File.join(home, 'cache') })
        yield fake, -> { checks.run(:mail).first }, -> { checks.run(:mail).drop(1) }
        assert_empty Dir.glob(File.join(home, 'cache', 'puri', '*')), 'the copy is gone'
      end
    end

    # @param fake [ThunderbirdDesktop::Testing::FakeProfile]
    # @param sql [String] run on its index
    # @return [void]
    def alter(fake, sql) = SQLite3::Database.new(fake.profile.gloda_path) { |db| db.execute(sql) }

    it 'is fine with a mail in it' do
      with_profile do |fake, check|
        fake.mail(from: 'mira@lumo.example', subject: 'Lunch?')
        assert_equal ['done', "Thunderbird's mail index, in #{fake.profile.dir}"], [check.call.state, check.call.text]
      end
    end

    it "names Thunderbird's setting while the index is empty or missing, as prefs.js can't tell on Fedora" do
      only_deleted = lambda do |fake|
        fake.mail(from: 'mira@lumo.example', subject: 'Lunch?')
        alter(fake, 'UPDATE messages SET deleted = 1')
      end
      [->(_) {}, only_deleted, ->(fake) { File.delete(fake.profile.gloda_path) }].each do |prepare|
        with_profile do |fake, check|
          prepare.call(fake)
          assert_equal 'todo', check.call.state
          assert_match(/index is empty.*Turn on search across all email accounts/, check.call.text)
        end
      end
    end

    it 'says that the search is off when prefs.js does, whatever the index holds' do
      with_profile do |fake, check|
        fake.mail(from: 'mira@lumo.example', subject: 'Lunch?')
        File.write(fake.profile.prefs_path, 'user_pref("mailnews.database.global.indexer.enabled", false);', mode: 'a')
        assert_match(/global search is off/, check.call.text)
      end
    end

    it 'waits for a Thunderbird that is writing' do
      with_profile do |fake, check|
        File.write("#{fake.profile.gloda_path}-journal", '')
        assert_equal 'note', check.call.state
      end
    end

    it "says so when it can't read this Thunderbird's index" do
      with_profile do |fake, check|
        alter(fake, 'ALTER TABLE messages RENAME TO mails')
        assert_equal 'todo', check.call.state
        assert_match(/\APuri finds no mail: can't read this version of Thunderbird's mail index/, check.call.text)
      end
    end

    it 'tells a Flatpak without a mail account to quit Puri, as a folder made since it started stays hidden' do
      Dir.mktmpdir('puri-checks') do |home|
        raw = JSON.parse(File.read(Puri::Core::Config::EXAMPLE))
                  .merge('thunderbird' => { 'enabled' => true, 'profile_dir' => home },
                         'documents' => { 'folder' => home })
        config = Puri::Core::Config.from_h(raw)
        outside, inside = [false, true].map { described_class.new(config, sandboxed: _1).run(:mail) }
        assert_equal %w[note note], [*outside, *inside].map(&:state)
        refute_match(/Ctrl\+Q|Flathub/, outside.first.text)
        assert_match(/quit Puri with Ctrl\+Q and open it again.*Flathub's Thunderbird/, inside.first.text)
      end
    end

    it "names a profile in a Flatpak by the user's folder, not by the sandbox's view of it" do
      Dir.mktmpdir('puri-checks') do |home|
        fake = ThunderbirdDesktop::Testing::FakeProfile.new(File.join(home, 'inside', 'thunderbird', 'p.default'))
        fake.mail(from: 'mira@lumo.example', subject: 'Lunch?')
        raw = { 'servers' => [{ 'id' => 's1', 'url' => 'http://127.0.0.1:1' }],
                'models' => [{ 'server' => 's1', 'model' => 'x' }],
                'thunderbird' => { 'profile_dir' => fake.profile.dir } }
        env = { 'XDG_CACHE_HOME' => File.join(home, 'cache'), 'XDG_CONFIG_HOME' => File.join(home, 'inside') }
        mail = lambda do |sandboxed, **more|
          described_class.new(Puri::Core::Config.from_h(raw), env: env.merge(more.transform_keys(&:to_s)), sandboxed:)
                         .run(:mail).first.text
        end
        assert_equal "Thunderbird's mail index, in ~/.config/thunderbird/p.default", mail.call(true)
        assert_equal "Thunderbird's mail index, in /etc/mira/thunderbird/p.default",
                     mail.call(true, HOST_XDG_CONFIG_HOME: '/etc/mira')
        assert_equal "Thunderbird's mail index, in #{fake.profile.dir}", mail.call(false)
      end
    end

    it 'says nothing of a calendar it can read' do
      with_profile do |fake, _, calendars|
        fake.event(title: 'Dentist', start: Time.now)
        assert_empty calendars.call
      end
    end

    it "tells for each calendar it can't read what to do in Thunderbird" do
      with_profile do |fake, _, calendars|
        fake.unsearched_calendar('Family')
        fake.unsearched_calendar('Work', reason: :switched_off)
        family, work = calendars.call
        assert_equal %w[todo todo], [family.state, work.state]
        assert_match(/“Family” keeps no copy on your disk.*Offline Support/, family.text)
        assert_match(/switched the calendar “Work” off by itself.*switch it on/, work.text)
      end
    end

    it 'tells the calendars apart that have one name' do
      with_profile do |fake, _, calendars|
        fake.unsearched_calendar('Work')
        fake.unsearched_calendar('Work', reason: :switched_off)
        assert_equal 2, calendars.call.map(&:id).uniq.size
      end
    end

    it 'waits for a Thunderbird that is writing its calendars, and still checks the mail' do
      with_profile do |fake, check, calendars|
        fake.mail(from: 'mira@lumo.example', subject: 'Lunch?')
        File.write("#{fake.profile.calendar_local_db}-journal", '')
        assert_equal ['note'], calendars.call.map(&:state)
        assert_equal 'done', check.call.state
      end
    end

    it "says so when it can't read this Thunderbird's calendars" do
      with_profile do |fake, _, calendars|
        SQLite3::Database.new(fake.profile.calendar_local_db) { _1.execute('ALTER TABLE cal_events RENAME TO events') }
        check, *others = calendars.call
        assert_empty others
        assert_equal 'todo', check.state
        assert_match(/\APuri finds no events: can't read this version of Thunderbird's calendar/, check.text)
      end
    end
  end

  it "says so when GNOME's file index refuses to be read, rather than offer to index anew" do
    refusing = Module.new do
      define_singleton_method(:unavailable_reason) { |**| nil }
      define_singleton_method(:read_text) do |_path|
        raise Pikuri::Fileindex::LocalSearch::CommandError, "Access to graph is disallowed 'DEFAULT'"
      end
    end
    Dir.mktmpdir('puri-checks') do |folder|
      File.write(File.join(folder, 'lease.docx'), 'a lease')
      index = Puri::Setup::FileIndex.new(backend: refusing, command: ['sh', '-c', 'echo Indexer is idle'])
      check = checks(folder, sandboxed: false).send(:indexed, index, folder)
      assert_equal "Puri can't read #{folder} in GNOME's file index: Access to graph is disallowed 'DEFAULT'",
                   check.text
      assert_nil check.fix
    end
  end

  it 'asks only the index in a Flatpak, which has neither its settings nor its command' do
    reason = nil
    backend = Module.new { define_singleton_method(:unavailable_reason) { |**| reason } }
    index = Puri::Setup::FileIndex.new(backend:, command: ['/nonexistent/localsearch'])
    Dir.mktmpdir('puri-checks') do |folder|
      check = -> { checks(folder, sandboxed: true).send(:indexed, index, folder) }
      assert_equal ['done', "Your documents, #{folder}, in GNOME's file index"], [check.call.state, check.call.text]
      reason = 'nothing there is indexed. Add it under GNOME Settings → Search.'
      assert_equal ['todo', "Puri can't search #{folder} yet: #{reason}"], [check.call.state, check.call.text]
      assert_nil check.call.fix
    end
  end
end
