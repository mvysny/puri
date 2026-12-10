# frozen_string_literal: true

require 'monitor'

RSpec.describe Puri::Core::TurnListener do
  e = Pikuri::Agent::Event
  c = Pikuri::Conversations::Event

  let(:events) { [] }
  let(:conversation) do
    Puri::Core::Conversation.new(id: 'c1', lock: Monitor.new, emit: ->(event) { events << event }, changed: -> {})
  end
  let(:listener) { described_class.new(conversation, server: 'http://llm/v1') }

  # @param content [String]
  # @return [void]
  def delta(content) = listener.on_event(Pikuri::Agent::Event::AssistantDelta.new(content:))

  # @return [Array<String>] the reply's text as each BlockChanged carried it
  def shown
    events.grep(Puri::Protocol::BlockChanged).map(&:block).grep(Puri::Protocol::Reply).map { _1.parts.map(&:markup).join }
  end

  # @return [Array<Puri::Protocol::Block>] the conversation's blocks now
  def blocks = conversation.transcript.blocks

  before do
    listener.on_event(c::TurnStarted.new(user_message: 'Avocado?', attachments: []))
    listener.on_event(e::UserTurn.new(content: 'Avocado?', attachments: [], mid_loop: false))
  end

  it 'shows the turn’s message as the turn starts, once' do
    assert_equal [Puri::Protocol::UserMessage.new(id: 'b1', text: 'Avocado?')], blocks
    assert_equal 'working', conversation.transcript.activity.state
  end

  it 'shows a message sent during the turn where the model reads it' do
    delta('Keep it cold.')
    listener.on_event(e::Assistant.new(content: 'Keep it cold.'))
    listener.on_event(e::UserTurn.new(content: 'How long?', attachments: [], mid_loop: true))
    assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Reply, Puri::Protocol::UserMessage], blocks.map(&:class)
    assert_equal 'How long?', blocks.last.text
  end

  it 'ends a cancelled turn in a notice' do
    listener.on_event(c::TurnEnded.new(outcome: :cancelled, error: nil, restarting: false))
    assert_equal Puri::Protocol::Notice.new(id: 'b2', text: 'Cancelled', error: false), blocks.last
  end

  it 'names the server in a failure it could not reach' do
    error = RubyLLM::ConnectionError.new('refused')
    listener.on_event(c::TurnEnded.new(outcome: :failed, error:, restarting: false))
    assert_equal "Can't reach the model at http://llm/v1: refused", blocks.last.text
    assert blocks.last.error
  end

  it 'shows every delta in one reply, then the final text whole' do
    delta('Keep ')
    delta('it cold')
    listener.on_event(e::Assistant.new(content: 'Keep it cold.'))
    assert_equal ['', 'Keep', 'Keep it cold', 'Keep it cold.'], shown
    assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Reply], blocks.map(&:class)
    assert_equal 'streaming', conversation.transcript.activity.state
  end

  it 'renders a reply that came with no delta' do
    listener.on_event(e::Assistant.new(content: 'Keep it **cold**.'))
    assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Reply], blocks.map(&:class)
    assert_equal 'Keep it <b>cold</b>.', shown.last
  end

  it 'leaves the reply alone on any other conversation event' do
    delta('Keep ')
    [c::PendingChanged.new(items: []), c::CancelRequested.new, c::Cleared.new].each { listener.on_event(_1) }
    delta('it cold.')
    assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Reply], blocks.map(&:class)
    assert_equal ['', 'Keep', 'Keep it cold.'], shown
  end

  it 'opens the next turn’s reply anew' do
    delta('Keep it cold.')
    listener.on_event(e::Assistant.new(content: 'Keep it cold.'))
    listener.on_event(c::TurnStarted.new(user_message: 'How long?', attachments: []))
    listener.on_event(e::UserTurn.new(content: 'How long?', attachments: [], mid_loop: false))
    delta('Days.')
    assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Reply] * 2, blocks.map(&:class)
    assert_equal 'Days.', blocks.last.parts.map(&:markup).join
  end

  describe 'a tool call' do
    # @param name [String]
    # @param argument [String]
    # @param display_name [String]
    # @return [void]
    def call(name, argument, display_name: 'WebSearch')
      listener.on_event(Pikuri::Agent::Event::ToolCall.new(tool_call_id: 't1', name:, arguments: {}, display_name:,
                                                           argument:))
    end

    # @param content [String]
    # @param summary [String]
    # @return [void]
    def result(content, summary)
      listener.on_event(Pikuri::Agent::Event::ToolResult.new(tool_call_id: 't1', name: 'web_search', content:,
                                                             summary:))
    end

    # @return [Puri::Protocol::Activity]
    def activity = conversation.transcript.activity

    it 'shows what runs under the progress bar, then a line once it has answered' do
      call('web_search', 'avocado preservation')
      assert_equal Puri::Protocol::Activity.new(state: 'working', status: 'Searching the web…'), activity

      result('1. Avocado …', 'Returned 1 search result')
      assert_equal Puri::Protocol::ToolLine.new(id: 'b2', text: '🔍 Searched: "avocado preservation"', error: false),
                   blocks.last
      assert_equal described_class::THINKING, activity
    end

    it 'shows a failed call in red, with the tool’s summary of it' do
      call('web_search', 'avocado')
      result('Error: every engine failed', 'Error: every engine failed')
      assert_equal Puri::Protocol::ToolLine.new(id: 'b2', text: '🔍 Searched: "avocado" — Error: every engine failed',
                                                error: true), blocks.last
    end

    it 'keeps the reply before the call, and opens a new one after it' do
      delta('Let me look.')
      listener.on_event(e::Assistant.new(content: 'Let me look.'))
      call('web_read_cached', 'a3f9c21e')
      assert_equal 'Reading a page…', activity.status
      result('URL: …', 'Read 12.4 kB')
      delta('Keep it cold.')
      assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Reply, Puri::Protocol::ToolLine,
                    Puri::Protocol::Reply], blocks.map(&:class)
      assert_equal '📄 Read a page the search found', blocks[2].text
    end

    it 'words a tool it doesn’t know by the tool’s own display strings' do
      call('dice', '2d6', display_name: 'Dice')
      assert_equal 'Dice…', activity.status
      result('7', 'Rolled 7')
      assert_equal '⚙ Dice: 2d6', blocks.last.text
    end

    it 'words a note it wrote by its path and what changed, which the user checks' do
      call('write', 'Notes/kettle-co.md', display_name: 'Write')
      assert_equal 'Writing a note…', activity.status
      result('Created Notes/kettle-co.md', 'Created, 12 lines')
      assert_equal '📝 Wrote: Notes/kettle-co.md — Created, 12 lines', blocks.last.text
    end

    it 'words a file search by its query' do
      call('fileindex_search', 'dentist referral', display_name: 'Fileindex Search')
      assert_equal 'Searching your files…', activity.status
      result('/home/u/Documents/Notes/dentist.md …', 'Found 5 files')
      assert_equal '🗂 Searched files: dentist referral', blocks.last.text
    end

    it 'words a Thunderbird search by its query, and a read without the id it took' do
      call('thunderbird_mail_search', 'invoice', display_name: 'Thunderbird Mail Search')
      assert_equal 'Searching your mail…', activity.status
      result('1. Invoice …', 'Found 1 message')
      assert_equal '📧 Searched mail: invoice', blocks.last.text

      call('thunderbird_mail_read', '<CAF1@mail.example.com>', display_name: 'Thunderbird Mail Read')
      result('From: …', 'Read 2 kB')
      assert_equal '📧 Read a mail', blocks.last.text
    end

    it 'says when a cancel cut the call short' do
      call('web_search', 'avocado')
      result(Pikuri::Agent::CANCELLED_RESULT, Pikuri::Agent::INTERRUPTED_SUMMARY)
      assert_equal Puri::Protocol::ToolLine.new(id: 'b2', text: '🔍 Searched: "avocado" — Interrupted', error: false),
                   blocks.last
    end

    it 'keeps saying “Cancelling…” through the steps a cancelled turn still reports' do
      conversation.cancelling
      call('web_search', 'avocado')
      result(Pikuri::Agent::CANCELLED_RESULT, Pikuri::Agent::INTERRUPTED_SUMMARY)
      delta('Keep')
      assert_equal '🔍 Searched: "avocado" — Interrupted', blocks[1].text
      assert_equal Puri::Core::Conversation::CANCELLING, activity
    end

    it 'shows an escape byte in the query, on one line, rather than letting it act' do
      call('web_search', "avo\e[2Kcado\nfresh")
      result('1. Avocado …', 'Returned 1 search result')
      assert_equal '🔍 Searched: "avo\\x1b[2Kcado fresh"', blocks.last.text
    end

    it 'shows nothing for an answer whose call never showed' do
      result('Error: interrupted', 'Interrupted')
      assert_equal [Puri::Protocol::UserMessage], blocks.map(&:class)
    end
  end

  it 'draws a draft the tool offered as a button under its line, titled from its URI' do
    uri = 'mailto:jana@example.com?subject=Hi&body=Hello'
    listener.on_event(e::ToolCall.new(tool_call_id: 't1', name: 'thunderbird_mail_compose', arguments: {},
                                      display_name: 'MailCompose', argument: 'jana@example.com'))
    listener.on_event(e::ToolResult.new(tool_call_id: 't1', name: 'thunderbird_mail_compose', content: 'Offered…',
                                        summary: 'Offered to the user', extra: { 'handoff' => uri }))
    line, button = blocks.last(2)
    assert_equal '✉ Drafted a mail: jana@example.com', line.text
    assert_equal Puri::Protocol::Handoff.new(id: button.id, uri:, title: 'Mail to jana@example.com: “Hi”'), button
  end

  describe 'a place tool' do
    let(:notebook) { Puri::Core::Places::Notebook.new(tiles: 'https://tile.example/{z}/{x}/{y}.png') }
    let(:listener) { described_class.new(conversation, server: 'http://llm/v1', notebook:) }
    let(:pin) { Puri::Protocol::Pin.new(label: '1', name: 'Jumbo (mall)', lat: 60.29, lon: 24.97, url: 'https://osm/1') }

    before do
      notebook.draw('Near: [1] Jumbo', pins: [pin])
      listener.on_event(e::ToolCall.new(tool_call_id: 't1', name: 'place_search', arguments: {},
                                        display_name: 'PlaceSearch', argument: 'Jumbo near home'))
      listener.on_event(e::ToolResult.new(tool_call_id: 't1', name: 'place_search', content: 'Near: [1] Jumbo',
                                          summary: 'Found 1 place'))
      listener.on_event(e::Assistant.new(content: '[1] Jumbo is in Vantaa.'))
    end

    it 'closes a completed turn with its map, under the answer' do
      listener.on_event(c::TurnEnded.new(outcome: :completed, error: nil, restarting: false))
      assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::ToolLine, Puri::Protocol::Reply, Puri::Protocol::Map],
                   blocks.map(&:class)
      assert_equal [pin], blocks.last.pins
      assert_equal '📍 Looked up: Jumbo near home', blocks[1].text
    end

    it 'shows no map under a cancelled turn, nor under the next' do
      listener.on_event(c::TurnEnded.new(outcome: :cancelled, error: nil, restarting: false))
      listener.on_event(c::TurnStarted.new(user_message: 'And?', attachments: []))
      listener.on_event(e::Assistant.new(content: 'Nothing more.'))
      listener.on_event(c::TurnEnded.new(outcome: :completed, error: nil, restarting: false))
      assert_empty blocks.grep(Puri::Protocol::Map)
    end
  end

  describe 'thinking' do
    let(:now) { [100.0] }
    let(:log) { Puri::Core::ThinkingLog.new }
    let(:listener) do
      described_class.new(conversation, server: 'http://llm/v1', thinking_log: log, clock: -> { now.first })
    end

    # @param content [String]
    # @return [void]
    def think(content) = listener.on_event(Pikuri::Agent::Event::ThinkingDelta.new(content:))

    # @param content [String]
    # @return [void]
    def thought(content) = listener.on_event(Pikuri::Agent::Event::Thinking.new(content:))

    # @return [Array<Puri::Protocol::Thinking>]
    def thoughts = blocks.grep(Puri::Protocol::Thinking)

    it 'streams a round into one block over the bar alone, done once the reply opens, then takes the final text' do
      think('The user')
      now[0] = 103.2
      think(' asks.')
      assert_equal Puri::Protocol::Thinking.new(id: 'b2', label: 'Thinking for 3 s (3 words)',
                                                paragraphs: ['The user asks.'], done: false), blocks.last
      assert_equal described_class::THINKING_ALOUD, conversation.transcript.activity

      now[0] = 109.0
      delta('Keep it cold.')
      assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Thinking, Puri::Protocol::Reply], blocks.map(&:class)
      assert_equal 'Thought for 9 s', thoughts.first.label
      assert thoughts.first.done

      now[0] = 112.0
      thought("The user asks.\n\nKeep it cold.")
      listener.on_event(e::Assistant.new(content: 'Keep it cold.'))
      assert_equal Puri::Protocol::Thinking.new(id: 'b2', label: 'Thought for 9 s',
                                                paragraphs: ['The user asks.', 'Keep it cold.'], done: true),
                   thoughts.first
      assert_equal 9.0, log.seconds("The user asks.\n\nKeep it cold.")
    end

    it 'opens a block per round, each closed by the tool call it led to' do
      think('Search first.')
      thought('Search first.')
      listener.on_event(e::ToolCall.new(tool_call_id: 't1', name: 'web_search', arguments: {},
                                        display_name: 'WebSearch', argument: 'avocado'))
      listener.on_event(e::ToolResult.new(tool_call_id: 't1', name: 'web_search', content: '1. Avocado',
                                          summary: 'Returned 1 search result'))
      assert_equal described_class::THINKING, conversation.transcript.activity
      think('Cold, then.')
      delta('Keep it cold.')
      assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Thinking, Puri::Protocol::ToolLine,
                    Puri::Protocol::Thinking, Puri::Protocol::Reply], blocks.map(&:class)
      assert(thoughts.all?(&:done))
      assert_equal [['Search first.'], ['Cold, then.']], thoughts.map(&:paragraphs)
    end

    it 'closes the round a cancel cut short, above the notice' do
      think('The user')
      listener.on_event(c::TurnEnded.new(outcome: :cancelled, error: nil, restarting: false))
      assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Thinking, Puri::Protocol::Notice], blocks.map(&:class)
      assert thoughts.first.done
    end

    it 'shows a round that came with no delta untimed, but never under its open reply' do
      thought('Hm.')
      assert_equal Puri::Protocol::Thinking.new(id: 'b2', label: 'Thought', paragraphs: ['Hm.'], done: true),
                   blocks.last

      delta('Keep it cold.')
      thought('Hm, again.')
      assert_equal [Puri::Protocol::UserMessage, Puri::Protocol::Thinking, Puri::Protocol::Reply], blocks.map(&:class)
      assert_empty log
    end
  end
end
