# frozen_string_literal: true

RSpec.describe Puri::Protocol do
  p = described_class
  summary = p::ConversationSummary.new(id: 'c1', title: 'Avocados', started_at: '2026-11-11T14:05:00+01:00',
                                       running: true, last_question: nil, asked_at: nil)
  reply = p::Reply.new(id: 'b2', parts: [p::Prose.new(markup: '<b>cold</b>'), p::Code.new(text: 'x < y'),
                                         p::Table.new(header: %w[A B], rows: [%w[1 2]])])
  [
    p::Transcript.new(conversation: 'c1', title: 'Avocados', activity: p::Activity::IDLE,
                      status: p::Status.new(model: 'Ornith 1.5'), pending: ['and bananas?'],
                      blocks: [p::UserMessage.new(id: 'b1', text: 'avocado?'),
                               p::Thinking.new(id: 'b8', label: 'Thought for 14 s', paragraphs: ['Hm.', 'Cold.'],
                                               done: true),
                               reply,
                               p::ToolLine.new(id: 'b3', text: '🔍 Searched: "x"', error: false),
                               p::ToolLine.new(id: 'b7', text: '🌦 Open-Meteo: x', error: false,
                                               markup: '🌦 <a href="https://open-meteo.com/">Open-Meteo</a>: x'),
                               p::Confirmation.new(id: 'b4', question: 'Move?', approve_label: 'Update',
                                                   destructive: true, state: 'pending'),
                               p::Notice.new(id: 'b5', text: 'Cancelled', error: false),
                               p::Map.new(id: 'b6', tiles: 'https://tile.example/{z}/{x}/{y}.png', license: '© OSM',
                                          pins: [p::Pin.new(label: '1', name: 'Jumbo', lat: 60.29, lon: 24.97,
                                                            url: 'https://www.openstreetmap.org/way/1'),
                                                 p::Pin.new(label: nil, name: 'Home', lat: 60.3, lon: 25.0,
                                                            url: 'https://www.openstreetmap.org/?mlat=60.3')],
                                          line: [[60.29, 24.97], [60.3, 25.0]], note: nil)]),
    p::BlockChanged.new(conversation: 'c1', block: reply),
    p::BlockRemoved.new(conversation: 'c1', block: 'b2'),
    p::ActivityChanged.new(conversation: 'c1', activity: p::Activity.new(state: 'working', status: 'Thinking…')),
    p::ConversationsChanged.new(conversations: [summary]),
    p::PendingChanged.new(conversation: 'c1', texts: ['and bananas?', 'and limes?']),
    p::StatusChanged.new(conversation: 'c1', status: p::Status.new(model: 'Ornith 1.5', context: '7.4k of 64.0k tokens',
                                                                   fill: 0.116, detail: 'msg #2  Δ+1.6k')),
    p::Models.new(names: ['Ornith 1.5', 'Qwen 3.6'], selected: 'Qwen 3.6'),
    p::DictationChanged.new(state: 'listening', status: 'Listening… press F5 when done', level: 0.42),
    p::DictationChanged.new(state: 'idle', text: 'buy avocados'),
    p::ChecksChanged.new(checks: [p::Check.new(id: 'documents', about: 'documents', state: 'todo', text: 'x',
                                               action: 'Add it')], running: true),
    p::ReleaseChanged.new(release: p::Release.new(version: '0.2', page: 'https://github.com/mvysny/puri/releases')),
    p::ServerTested.new(server: p::ServerSettings.new(url: 'http://box:8080', api_key: 'k'), models: %w[a b],
                        mistake: nil),
    p::Settings.new(**p::Settings.members.to_h { [_1, nil] },
                    servers: [p::ServerSettings.new(id: 's1', url: 'http://box:8080')],
                    models: [p::ModelSettings.new(server: 's1', model: 'qwen', params: '{"top_k":20}')], mail: true),
    [summary, nil, 'c1', 3, 1.5, true]
  ].each do |value|
    it "round-trips #{value.class.name.split('::').last} through JSON" do
      copy = p.round_trip(value)
      assert_equal value, copy
      refute_same value, copy
    end
  end

  it 'names each type without the namespace' do
    json = p.encode(p::BlockRemoved.new(conversation: 'c1', block: 'b2'))
    assert_equal({ 'conversation' => 'c1', 'block' => 'b2', 'type' => 'BlockRemoved' }, JSON.parse(json))
  end

  it "refuses what JSON can't carry back" do
    [{ a: 1 }, :sym, Time.now].each do |value|
      err = assert_raises(ArgumentError) { p.encode(value) }
      assert_includes err.message, "can't carry"
    end
  end

  it 'decodes nothing but its own messages' do
    ['{"type":"Kernel"}', '{"type":"Backend"}', '{"type":"Nope"}', '{"text":"no type"}'].each do |json|
      err = assert_raises(ArgumentError) { p.decode(json) }
      assert_includes err.message, 'not a Puri::Protocol message'
    end
  end

  it 'knows only the activity states it names' do
    err = assert_raises(ArgumentError) { p::Activity.new(state: 'napping') }
    assert_includes err.message, 'napping'
    assert p::Activity.new(state: 'confirming').running?
    refute p::Activity::IDLE.running?
  end
end
