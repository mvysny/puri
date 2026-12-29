# frozen_string_literal: true

require 'gtk_helper'

RSpec.describe 'Puri::Desktop::HandoffRow' do
  # Records what it is asked to open, and answers when told to, as the desktop does.
  recorder = Class.new do
    attr_reader :opened

    def initialize = @opened = []

    def open(uri, _parent, &answer)
      @opened << uri
      @answer = answer
    end

    def answer(problem) = @answer.call(problem)
  end

  let(:launcher) { recorder.new }
  let(:stage) { ->(_) { 'file:///x/handoff-1.ics' } }
  let(:block) do
    Puri::Protocol::Handoff.new(id: 'b7', uri: 'puri:event?title=Dentist&start=2026-07-20T14%3A00%3A00Z',
                                title: 'Add “Dentist”: Mon 20 Jul 2026, 14:00–15:00')
  end
  let(:row) { Puri::Desktop::HandoffRow.new(block, stage:, launcher:) }

  it 'opens what the backend staged, once per double click, and again later, answered or not' do
    assert_equal block.title, row.title
    assert row.button.sensitive?
    row.button.clicked
    refute row.button.sensitive?, 'a double click opens one window'
    wait_until('the button is back') { row.button.sensitive? }
    refute row.problem.visible?
    row.button.clicked
    assert_equal ['file:///x/handoff-1.ics'] * 2, launcher.opened
  end

  it "says under the button why the draft didn't open, until the next click" do
    row.button.clicked
    launcher.answer('no app opens it')
    wait_until('the button is back') { row.button.sensitive? }
    assert row.problem.visible?
    assert_equal "This draft didn't open: no app opens it", row.problem.text
    row.button.clicked
    refute row.problem.visible?
  end

  context 'when the file cannot be written' do
    let(:stage) { ->(_) { raise Errno::ENOSPC } }

    it 'says so, and asks the desktop nothing' do
      row.button.clicked
      assert_equal "This draft didn't open: No space left on device", row.problem.text
      assert_empty launcher.opened
    end
  end
end
