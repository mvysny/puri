# frozen_string_literal: true

require 'monitor'
require 'pikuri/testing'
require 'tmpdir'

# The events a live conversation hands its session, fed in directly: the gem's limiter and
# {Puri::Core::TurnListener} behind it, as the session wires them.
RSpec.describe Puri::Core::AgentSession do
  e = Pikuri::Agent::Event
  c = Pikuri::Conversations::Event

  let(:events) { [] }
  let(:lock) { Monitor.new }
  let(:conversation) do
    Puri::Core::Conversation.new(id: 'c1', lock:, emit: ->(event) { events << event }, changed: -> {})
  end
  let(:session) do
    store = Pikuri::Conversations::Store.new(root: @root, shell: 'puri')
    config = Puri::Core::Config.new(llms: [], servers: [], titler_llm: nil)
    transport = Pikuri::Testing.fake_transport { nil }
    models = Puri::Core::Models.new([Puri::Core::Models::Choice.new(name: 'Fake', transport:)])
    described_class.new(conversation, entry: store.create, store:, conversations: Pikuri::Conversations.new,
                                      transport:, models:, config:, lock:, saved: false)
  end

  describe 'Initializer.system_prompt' do
    # @return [String]
    def prompt(web: true, documents: true) = described_class::Initializer.system_prompt(web:, documents:)

    it 'says what the agent can reach' do
      assert_includes prompt, 'You can search the web'
      assert_includes prompt(web: false), "You can't search the web"
      assert_includes prompt, 'Notes/PURI.md is your memory'
      assert_includes prompt(documents: false), "You can't read the user's files or notes"
      assert prompt.start_with?('You are Puri')
    end

    it 'tells of the place tools, and the home address they need, only when it has them' do
      with = described_class::Initializer.system_prompt(web: true, documents: true, places: true)
      assert_includes with, 'place_search finds a place'
      assert_includes with, 'If your memory has none, ask the user for it'
      refute_includes prompt, 'place_search'
    end
  end

  describe 'Initializer.time_zone' do
    let(:now) { Time.new(2026, 11, 17, 9, 0, 0, '+02:00') }

    it 'names the zone TZ gives, with its offset' do
      assert_equal 'Europe/Helsinki (UTC+02:00)',
                   described_class::Initializer.time_zone(now, tz_env: ':Europe/Helsinki')
    end

    it 'reads the zone off the /etc/localtime link when TZ is unset' do
      Dir.mktmpdir('puri-tz') do |dir|
        File.symlink('/usr/share/zoneinfo/Europe/Helsinki', link = File.join(dir, 'localtime'))
        assert_equal 'Europe/Helsinki (UTC+02:00)',
                     described_class::Initializer.time_zone(now, tz_env: nil, localtime: link)
      end
    end

    it 'falls back to the offset alone when nothing names the zone' do
      assert_equal 'UTC+02:00', described_class::Initializer.time_zone(now, tz_env: nil, localtime: '/nonexistent')
    end
  end

  describe 'Initializer#configure' do
    # @param thunderbird [Puri::Core::Config::ThunderbirdTable, nil]
    # @param library [Puri::Core::Library, nil]
    # @param head [Puri::Core::Head]
    # @yieldparam script [Pikuri::Testing::Script] what the model answers, if it is asked
    # @return [Pikuri::Agent] built as a session's, its tools wired and its prompt Puri's
    def agent(thunderbird, library: nil, head: Puri::Core::Head::LOCAL, &script)
      config = Puri::Core::Config.new(llms: [], servers: [], titler_llm: nil, thunderbird:)
      initializer = described_class::Initializer.new(config, conversation, lock:, library:, cache_dir: @cache, head:)
      Pikuri::Agent.new(transport: Pikuri::Testing.fake_transport(&script),
                        system_prompt: initializer.system_prompt(nil)) do |c|
        initializer.configure(c, nil)
      end
    end

    around do |example|
      log = Pikuri.log_io
      Pikuri.log_io = StringIO.new
      Dir.mktmpdir('puri-cache') do |cache|
        @cache = File.join(cache, 'puri')
        example.run
      end
    ensure
      Pikuri.log_io = log
    end

    it "keeps each agent's Thunderbird snapshots in a folder of its own, until it closes" do
      Dir.mktmpdir('puri-thunderbird') do |profile_dir|
        table = Puri::Core::Config::ThunderbirdTable.new(profile_dir:)
        first = agent(table)
        second = agent(table)
        assert_equal 2, Dir.children(@cache).size
        assert_equal 0o700, File.stat(@cache).mode & 0o777
        first.close
        second.close
        assert_empty Dir.children(@cache)
      end
    end

    it 'wires the calendar and both hand-offs from the profile [thunderbird] names' do
      Dir.mktmpdir('puri-thunderbird') do |profile_dir|
        built = agent(Puri::Core::Config::ThunderbirdTable.new(profile_dir:))
        # No Gloda index in an empty profile, so no mail tools; the calendar says it is empty.
        assert_equal %w[calculator thunderbird_calendar_search thunderbird_calendar_read thunderbird_mail_compose
                        thunderbird_calendar_create], built.tools.map(&:name)
        assert_includes built.system_prompt, '<thunderbird_usage>'
      ensure
        built&.close
      end
    end

    it 'offers the drafts of a remote head, telling the model so, never Thunderbird' do
      Dir.mktmpdir('puri-thunderbird') do |profile_dir|
        built = agent(Puri::Core::Config::ThunderbirdTable.new(profile_dir:), head: Puri::Core::Head::REMOTE)
        assert_equal %w[calculator thunderbird_calendar_search thunderbird_calendar_read thunderbird_mail_compose
                        thunderbird_calendar_create], built.tools.map(&:name)
        assert_includes built.system_prompt, 'offer it to the user'
        refute_includes built.system_prompt, 'hand it off to Thunderbird'
        compose = built.tools.find { _1.name == 'thunderbird_mail_compose' }
        result = compose.run('to' => 'jana@example.com', 'subject' => 'Hi', 'body' => 'Hello')
        assert_equal({ 'handoff' => 'mailto:jana@example.com?subject=Hi&body=Hello' }, result.extra)
      ensure
        built&.close
      end
    end

    it 'wires no Thunderbird tool when [thunderbird] is off' do
      built = agent(nil)
      assert_empty built.tools.map(&:name).grep(/thunderbird/)
    ensure
      built&.close
    end

    it 'wires the place tools on one notebook, given OSM to ask' do
      config = Puri::Core::Config.new(llms: [], servers: [], titler_llm: nil)
      notebook = Puri::Core::Places::Notebook.new(tiles: 'https://tile.example/{z}/{x}/{y}.png')
      initializer = described_class::Initializer.new(config, conversation, lock:, cache_dir: @cache,
                                                                           osm: Puri::Core::Places::Osm.new, notebook:)
      built = Pikuri::Agent.new(transport: Pikuri::Testing.fake_transport { nil },
                                system_prompt: initializer.system_prompt(nil)) { initializer.configure(_1, nil) }
      assert_equal %w[calculator place_search route], built.tools.map(&:name)
      assert_includes built.system_prompt, 'place_search finds a place'
    ensure
      built&.close
    end

    it 'wires weather beside the place tools, given Open-Meteo to ask, and tells of it' do
      config = Puri::Core::Config.new(llms: [], servers: [], titler_llm: nil)
      notebook = Puri::Core::Places::Notebook.new(tiles: 'https://tile.example/{z}/{x}/{y}.png')
      http = Puri::Core::Http.new
      open_meteo = Puri::Core::Weather::OpenMeteo.new(http:)
      initializer = described_class::Initializer.new(config, conversation, lock:, cache_dir: @cache,
                                                                           osm: Puri::Core::Places::Osm.new(http:),
                                                                           notebook:, open_meteo:)
      built = Pikuri::Agent.new(transport: Pikuri::Testing.fake_transport { nil },
                                system_prompt: initializer.system_prompt(nil)) { initializer.configure(_1, nil) }
      assert_equal %w[calculator place_search route weather], built.tools.map(&:name)
      assert_includes built.system_prompt, 'For a trip or an event, find its place and dates'
    ensure
      built&.close
    end

    it 'wires no weather tool without the place tools' do
      config = Puri::Core::Config.new(llms: [], servers: [], titler_llm: nil)
      open_meteo = Puri::Core::Weather::OpenMeteo.new(http: Puri::Core::Http.new)
      initializer = described_class::Initializer.new(config, conversation, lock:, cache_dir: @cache, open_meteo:)
      built = Pikuri::Agent.new(transport: Pikuri::Testing.fake_transport { nil },
                                system_prompt: initializer.system_prompt(nil)) { initializer.configure(_1, nil) }
      assert_equal %w[calculator], built.tools.map(&:name)
      refute_includes built.system_prompt, 'weather'
    ensure
      built&.close
    end

    it 'wires play_music, given Rhythmbox' do
      config = Puri::Core::Config.new(llms: [], servers: [], titler_llm: nil)
      initializer = described_class::Initializer.new(config, conversation, lock:, cache_dir: @cache,
                                                                           rhythmbox: FakeRhythmbox.new)
      built = Pikuri::Agent.new(transport: Pikuri::Testing.fake_transport { nil },
                                system_prompt: initializer.system_prompt(nil)) { initializer.configure(_1, nil) }
      assert_equal %w[calculator play_music], built.tools.map(&:name)
      assert_includes built.system_prompt, 'For "my favourite music"'
    ensure
      built&.close
    end

    it 'wires only the calculator without [documents]' do
      built = agent(nil)
      assert_equal %w[calculator], built.tools.map(&:name)
      assert_includes built.system_prompt, "You can't read the user's files or notes"
    ensure
      built&.close
    end

    describe 'with [documents]' do
      around do |example|
        Dir.mktmpdir('puri-documents') do |folder|
          @folder = folder
          @library = Puri::Core::Library.new(Puri::Core::Config::Documents.new(folder:), backends: [FakeIndex.new])
          example.run
        end
      end

      it 'searches the desktop index, reads the folder, and has no grep' do
        built = agent(nil, library: @library)
        assert_equal %w[calculator fileindex_search fileindex_read read glob file_list edit write],
                     built.tools.map(&:name)
      ensure
        built&.close
      end

      it 'finds a document in the folder, and searches nowhere else' do
        File.write(File.join(@folder, 'lease.txt'), "The rent is 900 a month.\n")
        built = agent(nil, library: @library) do |llm|
          llm.tool_batch(['fileindex_search', { query: 'rent' }],
                         ['fileindex_search', { query: 'rent', folder: File.dirname(@folder) }])
          llm.reply('900 a month.')
        end
        assert_includes built.system_prompt, "The user's documents folder is #{@folder}."
        built.run_loop(user_message: 'What is my rent?')
        found, outside = built.export_history.messages.select { _1.role == 'tool' }.map(&:content)
        assert_includes found, File.join(@folder, 'lease.txt')
        assert_includes outside, "#{File.dirname(@folder)} is not inside the folders you can search"
      ensure
        built&.close
      end

      it 'tells the model its memory' do
        File.write(File.join(@folder, 'Notes', 'PURI.md'), "- signs as Alex\n")
        prompt = agent(nil, library: @library).system_prompt
        assert_includes prompt, %(<memory path="Notes/PURI.md">\n- signs as Alex\n</memory>)
      end

      it 'says the memory is yet to be written' do
        assert_includes agent(nil, library: @library).system_prompt,
                        'Notes/PURI.md does not exist yet or is empty'
      end

      it 'writes a note unasked, and nothing outside Notes/' do
        built = agent(nil, library: @library) do |llm|
          llm.tool_batch(['write', { path: 'Notes/PURI.md', content: "- signs as Alex\n" }],
                         ['write', { path: 'budget.csv', content: "rent,900\n" }])
          llm.reply('Noted.')
        end
        built.run_loop(user_message: 'Remember that I sign as Alex.')
        assert_equal "- signs as Alex\n", File.read(File.join(@folder, 'Notes', 'PURI.md'))
        refute File.exist?(File.join(@folder, 'budget.csv'))
      ensure
        built&.close
      end
    end
  end

  around do |example|
    Dir.mktmpdir('puri-session') do |root|
      @root = root
      example.run
    end
  end

  # @return [Array<String>] the reply's text as each BlockChanged carried it
  def shown
    events.grep(Puri::Protocol::BlockChanged).map(&:block).grep(Puri::Protocol::Reply).map { _1.parts.map(&:markup).join }
  end

  # @return [Array<Puri::Protocol::Block>] the conversation's blocks now
  def blocks = conversation.transcript.blocks

  # The first delta shows at once; the second, within the same frame, is held.
  before do
    session.on_event(c::TurnStarted.new(user_message: 'Avocado?', attachments: []))
    session.on_event(e::UserTurn.new(content: 'Avocado?', attachments: [], mid_loop: false))
    session.on_event(e::AssistantDelta.new(content: 'Keep '))
    session.on_event(e::AssistantDelta.new(content: 'it cold'))
  end

  it 'holds a delta past a conversation event, in the one reply' do
    session.on_event(c::CancelRequested.new)
    assert_equal ['', 'Keep'], shown
    session.on_event(e::Assistant.new(content: 'Keep it cold.'))
    assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Reply], blocks.map(&:class)
    assert_equal 'Keep it cold.', shown.last
  end

  it 'shows a failed turn’s tail, then the failure' do
    session.on_event(c::TurnEnded.new(outcome: :failed, error: RuntimeError.new('boom'), restarting: false))
    assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Reply, Puri::Protocol::Notice], blocks.map(&:class)
    assert_equal 'Keep it cold', shown.last
    assert blocks.last.error
  end
end
