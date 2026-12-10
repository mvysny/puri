# frozen_string_literal: true

RSpec.describe Puri::Web::Feed do
  p = Puri::Protocol

  let(:feed) { described_class.new(base: '/puri', heartbeat: nil) }
  after { feed.close }

  # @param queue [Thread::Queue]
  # @return [Array<String>] the frames it holds now
  def frames(queue) = Array.new(queue.size) { queue.pop }

  it 'renders a block once, for every tab showing its conversation, and for no other' do
    here = feed.subscribe('c1')
    also = feed.subscribe('c1')
    elsewhere = feed.subscribe('c2')
    feed.deliver(p::BlockChanged.new(conversation: 'c1', block: p::UserMessage.new(id: 'b1', text: 'hi')))
    frame = "event: block\ndata: {\"id\":\"b1\",\"kind\":\"user\",\"html\":\"<p class=\\\"text\\\">hi</p>\"}\n\n"
    assert_equal [frame], frames(here)
    assert_equal [frame], frames(also)
    assert_empty frames(elsewhere)
  end

  it "sends a conversation's turn, status and queue as data, and the list of conversations to every tab" do
    here = feed.subscribe('c1')
    none = feed.subscribe(nil)
    feed.deliver(p::ActivityChanged.new(conversation: 'c1', activity: p::Activity.new(state: 'working', status: 'Hm…')))
    feed.deliver(p::StatusChanged.new(conversation: 'c1', status: p::Status.new(model: 'Ornith 1.5')))
    feed.deliver(p::PendingChanged.new(conversation: 'c1', texts: ['and limes?']))
    feed.deliver(p::BlockRemoved.new(conversation: 'c1', block: 'b2'))
    summary = p::ConversationSummary.new(id: 'c1', title: 'Avocados', started_at: '2026-12-10T09:00:00+01:00',
                                         running: true, last_question: nil, asked_at: nil)
    feed.deliver(p::ConversationsChanged.new(conversations: [summary]))
    assert_equal(%w[activity status pending remove conversations], frames(here).map { _1[/\Aevent: (\w+)/, 1] })
    list = frames(none)
    assert_equal 1, list.size
    assert_includes list.first, 'data-id=\"c1\"'
    assert_includes list.first, 'href=\"/puri/c/c1\"'
  end

  it 'drops what no tab draws, such as dictation' do
    here = feed.subscribe(nil)
    feed.deliver(p::DictationChanged.new(state: 'idle'))
    assert_empty frames(here)
  end

  it 'starts a tab from the whole conversation' do
    transcript = p::Transcript.new(conversation: 'c1', title: 'Avocados', activity: p::Activity::IDLE,
                                   blocks: [p::UserMessage.new(id: 'b1', text: 'x')], status: p::Status.new(model: 'M'),
                                   pending: ['y'])
    data = JSON.parse(feed.snapshot(transcript)[/^data: (.*)$/, 1])
    assert_equal({ 'blocks' => [{ 'id' => 'b1', 'kind' => 'user', 'html' => '<p class="text">x</p>' }],
                   'activity' => { 'state' => 'idle', 'status' => '' },
                   'status' => { 'model' => 'M', 'context' => '', 'fill' => nil, 'detail' => '' },
                   'pending' => ['y'], 'title' => 'Avocados' }, data)
  end

  it 'ends every stream on close, and any that comes after at once' do
    here = feed.subscribe('c1')
    feed.close
    assert_nil here.pop
    assert_nil feed.subscribe('c1').pop
    refute feed.ping
  end

  it 'pings every tab on a thread of its own, until it closes' do
    pinged = described_class.new(base: '', heartbeat: 0.01)
    here = pinged.subscribe('c1')
    assert_equal ": ping\n\n", here.pop
    pinged.close
  end
end
