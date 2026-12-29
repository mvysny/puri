# frozen_string_literal: true

require 'gtk_helper'

RSpec.describe 'Puri::Desktop::SetupWindow' do
  let(:backend) { Puri::Dummy::Setup.new(pace: 0.02) { |event| client.deliver(event) } }
  let(:client) { Puri::Desktop::SetupClient.new(backend) }
  let(:window) { Puri::Desktop::SetupWindow.new(GTK_APP, client) }

  after do
    window.destroy
    backend.close
  end

  # @return [Array<Puri::Desktop::CheckLine>]
  def lines = window.checks.lines

  # @return [void]
  def check
    window.present
    client.check
    wait_until('the checks are in') { !lines.empty? && window.summary != 'Checking what Puri needs…' }
  end

  it 'lists every check, what needs the user first, and says how many do' do
    check
    assert_equal '2 things need you', window.summary
    assert_equal(%w[todo todo done], lines.map { _1.check.state })
    assert_equal([false, true, false], lines.map { _1.button.visible? })
    assert_equal "Add it to the index's Search Locations", lines[1].button.label
  end

  it "fixes what it can on the check's button, which goes meanwhile" do
    check
    lines[1].button.signal_emit('clicked')
    wait_until('it is at it') { lines[1].check.busy? }
    refute lines[1].button.visible?
    wait_until('it is done') { window.summary == 'One thing needs you' }
  end

  it 'hides and hands over on its Open Puri button' do
    opened = 0
    window.on_done { opened += 1 }
    window.present
    window.done.signal_emit('clicked')
    refute window.visible?
    assert_equal 1, opened
  end

  it 'names each feature the first config leaves off' do
    about = Puri::Desktop::SetupWindow::ABOUT
    assert_includes about, 'but web search, which needs a key of yours, and dictation'
    assert_includes about, 'https://puri-ai.de/dictation.html'
  end

  it 'makes the addresses in a text links, and shows the rest as it is' do
    assert_equal 'a &lt;b&gt; &amp; <a href="https://puri-ai.de/server.html">https://puri-ai.de/server.html</a>. c',
                 Puri::Desktop::Links.markup('a <b> & https://puri-ai.de/server.html. c')
    assert_equal 'http://127.0.0.1:8080', Puri::Desktop::Links.markup('http://127.0.0.1:8080')
  end
end
