# frozen_string_literal: true

require 'json'
require 'tmpdir'

# The checks on real programs and servers are `spec/setup_spec.rb`'s.
RSpec.describe Puri::Setup::Checks do
  # @param folder [String] the documents'
  # @param sandboxed [Boolean]
  # @return [Puri::Setup::Checks]
  def checks(folder, sandboxed:)
    raw = JSON.parse(File.read(Puri::Core::Config::EXAMPLE)).merge('documents' => { 'folder' => folder })
    described_class.new(Puri::Core::Config.from_h(raw), sandboxed:)
  end

  describe 'the mail index' do
    # @param messages [Array<Integer>, nil] each one's `deleted`; nil writes no index
    # @param prefs [String] in prefs.js, beside the account
    # @yieldparam profile [String] the folder of a Thunderbird profile with a mail account
    # @yieldparam check [Proc] the mail check on it
    # @return [void]
    def with_profile(messages, prefs: '')
      Dir.mktmpdir('puri-checks') do |home|
        profile = File.join(home, 'p.default-release')
        FileUtils.mkdir_p(profile)
        File.write(File.join(profile, 'prefs.js'), %(user_pref("mail.server.server1.type", "imap");\n#{prefs}))
        if messages
          SQLite3::Database.new(File.join(profile, 'global-messages-db.sqlite')) do |db|
            db.execute('CREATE TABLE messages(id INTEGER PRIMARY KEY, deleted INTEGER)')
            messages.each { db.execute('INSERT INTO messages(deleted) VALUES (?)', [_1]) }
          end
        end
        raw = JSON.parse(File.read(Puri::Core::Config::EXAMPLE))
                  .merge('thunderbird' => { 'enabled' => true, 'profile_dir' => profile },
                         'documents' => { 'folder' => home })
        checks = described_class.new(Puri::Core::Config.from_h(raw),
                                     env: { 'XDG_CACHE_HOME' => File.join(home, 'cache') })
        yield profile, -> { checks.run(:mail).first }
        assert_empty Dir.glob(File.join(home, 'cache', 'puri', '*')), 'the copy is gone'
      end
    end

    it 'is fine with a mail in it' do
      with_profile([1, 0]) do |profile, check|
        assert_equal ['done', "Thunderbird's mail index, in #{profile}"], [check.call.state, check.call.text]
      end
    end

    it "names Thunderbird's setting while the index is empty or missing, as prefs.js can't tell on Fedora" do
      [[], [1], nil].each do |messages|
        with_profile(messages) do |_, check|
          assert_equal 'todo', check.call.state
          assert_match(/index is empty.*Turn on search across all email accounts/, check.call.text)
        end
      end
    end

    it 'says that the search is off when prefs.js does, whatever the index holds' do
      with_profile([0], prefs: 'user_pref("mailnews.database.global.indexer.enabled", false);') do |_, check|
        assert_match(/global search is off/, check.call.text)
      end
    end

    it 'waits for a Thunderbird that is writing' do
      with_profile([0]) do |profile, check|
        File.write(File.join(profile, 'global-messages-db.sqlite-journal'), '')
        assert_equal 'note', check.call.state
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
