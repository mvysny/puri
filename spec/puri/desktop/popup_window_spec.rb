# frozen_string_literal: true

require 'gtk_helper'

# The whole UI against the dummy Core, wired as exe/puri wires it.
RSpec.describe 'Puri::Desktop::PopupWindow' do
  p = Puri::Protocol

  let(:pace) { 0 }
  let(:core) { Puri::Dummy::Backend.new(think: 0, pace:, title_delay: 0) { |event| client.deliver(event) } }
  let(:client) { Puri::Desktop::BackendClient.new(core) }
  let(:setup_backend) { Puri::Dummy::Setup.new(pace: 0) { |event| setup.deliver(event) } }
  let(:setup) { Puri::Desktop::SetupClient.new(setup_backend) }
  let(:window) { Puri::Desktop::PopupWindow.new(GTK_APP, client, setup) }
  let(:view) { window.conversation_view }

  after do
    window.destroy
    setup_backend.close
    core.close
  end

  # @param text [String]
  # @return [void]
  def ask(text)
    view.entry.text = text
    view.entry.signal_emit('activate')
  end

  # @return [Integer] what the pill takes of the window
  def content_height = window.content.measure(Gtk::Orientation::VERTICAL, -1)[1]

  # @return [void]
  def wait_for_idle
    wait_until('the turn ends') { view.conversation && !view.activity.running? && !core_running? }
  end

  # @return [Boolean]
  def core_running? = core.load_conversation(view.conversation).activity.running?

  it 'opens as the pill: the entry alone' do
    window.present
    refute window.expanded?
    refute view.transcript.visible?
    assert window.has_css_class?('pill')
  end

  it 'has its full size already as the pill, so GNOME places it with room to expand' do
    window.present
    size = [window.default_width, window.default_height]
    assert_operator content_height, :<, window.default_height / 4
    assert_equal Gtk::Align::START, window.content.valign
    ask('hi')
    assert_equal size, [window.default_width, window.default_height]
    assert_equal Gtk::Align::FILL, window.content.valign
  end

  it 'expands on the first question, streams the answer, and takes the title' do
    window.present
    ask('  how do I keep an avocado?  ')
    assert window.expanded?
    assert view.transcript.visible?
    assert_equal '', view.entry.text
    wait_until('the answer is shown') { view.transcript.blocks.last.is_a?(p::Reply) && !view.activity.running? }
    assert_equal 'how do I keep an avocado?', view.transcript.blocks.first.text
    wait_until('the title lands') { window.header_title == 'How do I keep an avocado' }
  end

  it 'says that something needs the user, until told not to' do
    window.present
    wait_until('the setup is checked') { window.setup_notice.visible? }
    assert_equal '2 things need you', window.setup_notice.text
    assert_equal 'app.setup', window.setup_notice.show_button.action_name
    window.setup_notice.dismiss_button.signal_emit('clicked')
    refute window.setup_notice.visible?
    window.activate_action('hide', nil)
    window.present
    setup.check
    3.times { wait_until('the main loop turns') { !GLib::MainContext.default.pending? } }
    refute window.setup_notice.visible?
  end

  it 'ignores Enter on an empty entry' do
    ask('   ')
    refute window.expanded?
    assert_empty core.list_conversations
  end

  context 'with a confirmation pending' do
    before do
      ask('reschedule the dentist in my calendar')
      wait_until('it asks') { view.activity.state == 'confirming' }
    end

    let(:confirmation) { view.transcript.blocks.grep(p::Confirmation).last }

    it 'approves through the button' do
      view.transcript.row(confirmation.id).approve_button.signal_emit('clicked')
      wait_for_idle
      assert_equal 'approved', view.transcript.blocks.find { _1.id == confirmation.id }.state
    end

    it 'redirects with typed words, which never press a button' do
      ask('make it Friday')
      wait_until('it asks again') { view.transcript.blocks.grep(p::Confirmation).last.id != confirmation.id }
      assert_equal 'redirected', view.transcript.blocks.find { _1.id == confirmation.id }.state
    end

    it 'cancels and hides on Escape' do
      window.present
      window.activate_action('escape', nil)
      refute window.visible?
      wait_until('Core cancelled it') { !core.list_conversations.first.running }
      assert_equal 'cancelled', core.load_conversation(confirmation_conversation).blocks
                                    .grep(p::Confirmation).last.state
    end

    # @return [String] the conversation, read from Core: hiding forgot it
    def confirmation_conversation = core.list_conversations.first.id
  end

  context 'while a reply streams' do
    let(:pace) { 0.01 }

    it 'stops it on the first Escape and stays open; the second Escape hides' do
      window.present
      ask('something long')
      wait_until('words arrive') { view.activity.state == 'streaming' }
      window.activate_action('escape', nil)
      assert window.visible?
      wait_until('the cancel lands') { view.transcript.blocks.last.is_a?(p::Notice) }
      assert_equal 'Cancelled', view.transcript.blocks.last.text
      window.activate_action('escape', nil)
      refute window.visible?
    end
  end

  context 'dictating' do
    let(:row) { view.dictation_row }

    # F5, then some 0.7 s of the dummy's voice, past the clip Core won't send.
    #
    # @return [void]
    def listen
      # Or it comes while these measure the pill, and grows it too.
      window.setup_notice.dismiss_button.signal_emit('clicked')
      window.present
      window.activate_action('dictate', nil)
      wait_until('it listens') { row.visible? && view.dictation.state == 'listening' }
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      wait_until('0.7 s pass') { Process.clock_gettime(Process::CLOCK_MONOTONIC) - started > 0.7 }
    end

    it 'shows the mic in the entry' do
      assert_equal 'audio-input-microphone-symbolic', view.entry.secondary_icon_name
    end

    it 'listens on F5, the level rising, and types what it heard at the cursor on the next' do
      view.entry.text = 'note:'
      view.entry.position = -1
      listen
      assert_equal 'Listening… press F5 when done', row.status.text
      assert row.level.visible?
      assert_operator row.level.value, :>, 0
      grown = content_height
      window.activate_action('dictate', nil)
      wait_until('the words land') { view.entry.text == 'note: Remind me to buy avocados on Friday.' }
      refute row.visible?
      refute window.expanded?, 'dictating is no question'
      assert_operator content_height, :<, grown, 'the pill shrinks back'
    end

    it 'drops the dictation on Escape and stays open' do
      listen
      window.activate_action('escape', nil)
      assert window.visible?
      wait_until('it is dropped') { view.dictation.state == 'idle' && !row.visible? }
      assert_equal '', view.entry.text
    end

    it 'drops the dictation on hiding' do
      listen
      window.activate_action('hide', nil)
      wait_until('it is dropped') { view.dictation.state == 'idle' }
      assert_equal '', view.entry.text
    end
  end

  it 'comes back as an empty pill after hiding, and Up recalls the last question' do
    window.present
    ask('hi there')
    wait_for_idle
    window.activate_action('hide', nil)
    window.present
    refute window.expanded?
    assert_nil view.conversation
    assert view.entry.recall_question
    assert_equal 'hi there', view.entry.text
  end

  it 'comes to the front as it is when presented while showing, unfocused' do
    window.present
    ask('hi there')
    wait_until('the answer is shown') { view.transcript.blocks.last.is_a?(p::Reply) && !view.activity.running? }
    other = Gtk::Window.new
    other.application = GTK_APP
    other.present
    wait_until('it loses focus') { !window.active? }
    maps = 0
    window.signal_connect('map') { maps += 1 }
    window.present
    assert_equal 1, maps, 'mapped afresh: GNOME focuses only a new window'
    assert window.expanded?
    assert_equal 'hi there', view.transcript.last_question
  ensure
    other&.destroy
  end

  it 'leaves a running turn alone on ×' do
    window.present
    ask('reschedule the dentist in my calendar')
    wait_until('it asks') { view.activity.state == 'confirming' }
    window.activate_action('hide', nil)
    sleep 0.05
    assert core.list_conversations.first.running
  end

  it 'starts a new conversation on Ctrl+N, in the expanded window' do
    ask('hi')
    wait_for_idle
    window.activate_action('new-conversation', nil)
    assert window.expanded?
    assert_nil view.conversation
    assert view.transcript.empty?
    ask('again')
    wait_until('a second conversation') { core.list_conversations.size == 2 }
  end

  it 'opens the history, wider, and loads a conversation picked there' do
    window.present
    ask('first question')
    wait_for_idle
    first = view.conversation
    window.activate_action('new-conversation', nil)
    ask('second question')
    wait_for_idle

    width = window.default_width
    window.activate_action('toggle-history', nil)
    assert window.history_visible?
    assert_equal width + Puri::Desktop::PopupWindow::SIDEBAR_WIDTH, window.default_width
    wait_until('both are listed') { window.sidebar.rows.size == 2 }

    row = window.sidebar.rows.find { _1.summary.id == first }
    window.sidebar.list.signal_emit('row-activated', row)
    assert_equal first, view.conversation
    assert_equal 'first question', view.transcript.last_question

    window.activate_action('toggle-history', nil)
    assert_equal width, window.default_width
  end

  it 'opens the history on Ctrl+F, even from the pill' do
    window.present
    window.activate_action('search', nil)
    assert window.expanded?
    assert window.history_visible?
  end

  describe 'the status bar' do
    let(:bar) { view.status_bar }

    it 'shows once expanded, on the model new conversations start on' do
      window.present
      refute bar.visible?
      assert_equal 'Dummy', bar.model_name
      ask('hi')
      assert bar.visible?
    end

    it 'counts the answer into the context' do
      ask('how do I keep an avocado?')
      wait_until('the tokens are counted') { bar.detail.label.start_with?('msg #1') }
      assert_match(/\A\d+\.\dk of 32\.0k tokens\z/, bar.context.label)
    end

    it 'switches the conversation shown, and the new ones after it' do
      ask('hi')
      wait_for_idle
      bar.model.selected = 1
      wait_until('the pick lands') { core.load_conversation(view.conversation).status.model == 'Dummy, no thinking' }
      window.new_conversation
      assert_equal 'Dummy, no thinking', bar.model_name
    end

    it 'shows the model of each conversation opened' do
      ask('hi')
      wait_for_idle
      first = view.conversation
      core.select_model(first, 'Dummy, no thinking')
      core.select_model(nil, 'Dummy')
      window.new_conversation
      assert_equal 'Dummy', bar.model_name
      view.conversation = first
      assert_equal 'Dummy, no thinking', bar.model_name
    end
  end
end
