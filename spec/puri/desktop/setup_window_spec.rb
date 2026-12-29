# frozen_string_literal: true

require 'gtk_helper'

RSpec.describe 'Puri::Desktop::SetupWindow' do
  let(:pace) { 0 }
  let(:backend) { Puri::Dummy::Setup.new(pace:) { |event| client.deliver(event) } }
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
    assert_equal(%w[todo todo done note], lines.map { _1.check.state })
    assert_equal([true, false, false, false], lines.map { _1.button.visible? })
    assert_equal 'Download it from Hugging Face, 488 MB', lines.first.button.label
  end

  context 'downloading' do
    let(:pace) { 0.02 }

    it 'cancels, carries on and finishes, all from the one button' do
      check
      button = lines.first.button
      button.signal_emit('clicked')
      wait_until('it downloads') { lines.first.check.busy? && lines.first.check.progress.positive? }
      assert_equal 'Cancel', button.label
      button.signal_emit('clicked')
      wait_until('it stops') { lines.first.check.todo? }
      button.signal_emit('clicked')
      wait_until('it is down') { window.summary == 'One thing needs you' }
    end
  end

  it 'hides and hands over on its Open Puri button' do
    opened = 0
    window.on_done { opened += 1 }
    window.present
    window.done.signal_emit('clicked')
    refute window.visible?
    assert_equal 1, opened
  end

  it 'makes the addresses in a text links, and shows the rest as it is' do
    assert_equal 'a &lt;b&gt; &amp; <a href="https://puri-ai.de/server.html">https://puri-ai.de/server.html</a>. c',
                 Puri::Desktop::Links.markup('a <b> & https://puri-ai.de/server.html. c')
    assert_equal 'http://127.0.0.1:8080', Puri::Desktop::Links.markup('http://127.0.0.1:8080')
  end
end
