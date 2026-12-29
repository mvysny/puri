# frozen_string_literal: true

require 'gtk_helper'

RSpec.describe 'Puri::Desktop::TranscriptView' do
  p = Puri::Protocol

  let(:answers) { [] }
  let(:view) { Puri::Desktop::TranscriptView.new(stage: ->(uri) { uri }) { |id, approved| answers << [id, approved] } }

  # @return [Array<Gtk::Widget>] the column's rows, the progress row and the queued messages last
  def rows
    column = view.child.child.child # the viewport ScrolledWindow adds, the clamp, the column
    child = column.first_child
    [].tap do |all|
      while child
        all << child
        child = child.next_sibling
      end
    end
  end

  it 'shows a transcript, one row per block, in order' do
    view.transcript = p::Transcript.new(
      conversation: 'c1', title: 'Avocados', activity: p::Activity::IDLE,
      status: p::Status.new(model: 'Ornith 1.5'),
      blocks: [p::UserMessage.new(id: 'b1', text: 'avocado?'),
               p::ToolLine.new(id: 'b2', text: '🔍 Searched: "avocado"', error: false),
               p::Reply.new(id: 'b3', parts: [p::Prose.new(markup: '<b>cold</b>')]),
               p::Notice.new(id: 'b4', text: 'Cancelled', error: false)]
    )
    assert_equal(%w[UserMessageRow ToolLineRow ReplyView NoticeRow ProgressRow QueuedMessages],
                 rows.map { _1.class.name.split('::').last })
    assert_equal 'avocado?', view.last_question
  end

  it 'replaces a block in place, appends a new one before the progress row' do
    view.upsert(p::Reply.new(id: 'b1', parts: [p::Prose.new(markup: 'Keep')]))
    prose = view.row('b1').first_child
    view.upsert(p::Reply.new(id: 'b1', parts: [p::Prose.new(markup: 'Keep it <b>cold</b>')]))
    assert_same prose, view.row('b1').first_child, 'a streamed delta updates the same label'
    assert_equal 'Keep it cold', prose.text

    view.upsert(p::Notice.new(id: 'b2', text: 'Cancelled', error: false))
    assert_equal [view.row('b1'), view.row('b2')], rows.first(2)
    assert_kind_of Puri::Desktop::ProgressRow, rows[-2]
  end

  it 'draws code and tables as widgets of their own' do
    view.upsert(p::Reply.new(id: 'b1', parts: [p::Code.new(text: 'x < y'),
                                               p::Table.new(header: %w[A B], rows: [%w[1 2]])]))
    code = view.row('b1').first_child
    table = view.row('b1').last_child
    assert_kind_of Puri::Desktop::CodeBlock, code
    assert_equal 'x < y', code.child.child.text
    assert_equal '2', table.grid.get_child_at(1, 1).text
  end

  it 'draws a map under an answer' do
    pin = p::Pin.new(label: '1', name: 'Jumbo', lat: 60.29, lon: 24.97, url: 'https://www.openstreetmap.org/way/1')
    view.upsert(p::Map.new(id: 'b1', tiles: Puri::Dummy::TileServer.url, license: '© OSM', pins: [pin], line: [],
                           note: nil))
    assert_kind_of Puri::Desktop::PlaceMap, view.row('b1')
  end

  it "draws a draft's button, which opens what the backend staged for it" do
    view.upsert(p::Handoff.new(id: 'b1', uri: 'mailto:jana@example.com', title: 'Mail to jana@example.com'))
    assert_kind_of Puri::Desktop::HandoffRow, view.row('b1')
    assert_equal 'Mail to jana@example.com', view.row('b1').title
  end

  it "draws a tool line's markup, so its credit is a link, and a plain line as text" do
    view.upsert(p::ToolLine.new(id: 'b1', text: '🌦 Weather from Open-Meteo: x <y>', error: false,
                                markup: '🌦 Weather from <a href="https://open-meteo.com/">Open-Meteo</a>: x &lt;y&gt;'))
    row = view.row('b1')
    assert_equal '🌦 Weather from Open-Meteo: x <y>', row.text
    assert row.use_markup?
    view.upsert(p::ToolLine.new(id: 'b1', text: '🔍 Searched: "<b>"', error: false))
    assert_equal '🔍 Searched: "<b>"', row.text
    refute row.use_markup?
  end

  it 'drops a removed block, and ignores one it never showed' do
    view.upsert(p::UserMessage.new(id: 'b1', text: 'hi'))
    view.remove('b1')
    view.remove('nope')
    assert view.empty?
  end

  it 'shows the progress and its status only while the turn works' do
    progress = rows[-2]
    view.activity = p::Activity.new(state: 'working', status: 'Searching the web…')
    assert progress.visible?
    assert_equal 'Searching the web…', progress.status
    view.activity = p::Activity.new(state: 'streaming')
    refute progress.visible?
  end

  it 'shows the bar alone while a thought says what the turn does' do
    progress = rows[-2]
    view.activity = Puri::Core::TurnListener::THINKING_ALOUD
    assert progress.visible?
    refute progress.last_child.visible?, 'no status line'
    view.activity = Puri::Core::TurnListener::THINKING
    assert progress.last_child.visible?
  end

  describe 'a thought' do
    # @param id [String]
    # @param done [Boolean]
    # @param paragraphs [Array<String>]
    # @return [Puri::Protocol::Thinking]
    def thought(id, done:, paragraphs: ['The user asks.'])
      Puri::Protocol::Thinking.new(id:, label: done ? 'Thought for 14 s' : 'Thinking for 3 s (3 words)',
                                   paragraphs:, done:)
    end

    it 'shows its label closed, its paragraphs once opened, updating only the one that grew' do
      view.upsert(thought('b1', done: false, paragraphs: ['The user asks.', 'I should']))
      row = view.row('b1')
      assert_kind_of Puri::Desktop::ThinkingRow, row
      assert_equal 'Thinking for 3 s (3 words)', row.label
      refute row.expanded?
      first = row.child.first_child
      view.upsert(thought('b1', done: true, paragraphs: ['The user asks.', 'I should search.']))
      assert_same first, row.child.first_child
      assert_equal ['The user asks.', 'I should search.'], [first.text, row.child.last_child.text]
      assert_equal 'Thought for 14 s', row.label
    end

    it 'opens the next one as it starts once one was opened while it streamed, until one is closed so' do
      view.upsert(thought('b1', done: false))
      view.row('b1').expanded = true
      view.upsert(thought('b1', done: true))
      assert view.row('b1').expanded?, 'a finished thought stays open'

      view.upsert(thought('b2', done: false))
      assert view.row('b2').expanded?
      view.row('b2').expanded = false
      view.row('b1').expanded = true
      view.upsert(thought('b3', done: false))
      refute view.row('b3').expanded?, 'opening a finished one changes nothing'
    end

    it 'loads a finished one closed, a streaming one as the last one opened' do
      view.upsert(thought('b1', done: false))
      view.row('b1').expanded = true
      view.transcript = p::Transcript.new(conversation: 'c2', title: 'Avocados', activity: p::Activity::IDLE,
                                          status: p::Status.new(model: 'Ornith 1.5'),
                                          blocks: [thought('b1', done: true), thought('b2', done: false)])
      refute view.row('b1').expanded?
      assert view.row('b2').expanded?
    end
  end

  it 'shows the messages the agent has not read yet at the bottom, dimmed, until it reads them' do
    queued = rows.last
    refute queued.visible?
    view.pending = ['and bananas?', 'and limes?']
    assert queued.visible?
    bubbles = queued.first_child
    texts = [bubbles.first_child, bubbles.last_child].map { _1.first_child.text }
    assert_equal ['and bananas?', 'and limes?'], texts
    assert queued.has_css_class?('puri-queued')

    view.upsert(p::UserMessage.new(id: 'b1', text: 'and bananas?'))
    view.pending = ['and limes?']
    assert_equal [view.row('b1'), queued], [rows.first, rows.last]
    view.pending = []
    refute queued.visible?
  end

  it 'takes the queued messages from a transcript loaded' do
    view.transcript = p::Transcript.new(conversation: 'c1', title: 'Avocados', activity: p::Activity::IDLE,
                                        status: p::Status.new(model: 'Ornith 1.5'), blocks: [],
                                        pending: ['and bananas?'])
    assert_equal ['and bananas?'], view.pending
    view.transcript = nil
    assert_empty view.pending
  end

  it 'answers a confirmation through its buttons, then shows the outcome' do
    pending = p::Confirmation.new(id: 'b1', question: 'Move “Dentist”?', approve_label: 'Update',
                                  destructive: true, state: 'pending')
    view.upsert(pending)
    row = view.row('b1')
    assert row.approve_button.has_css_class?('destructive-action')
    row.approve_button.signal_emit('clicked')
    assert_equal [%w[b1] + [true]], answers

    view.upsert(pending.with(state: 'approved'))
    refute row.approve_button.parent.visible?
  end
end
