# frozen_string_literal: true

require 'gtk_helper'

RSpec.describe 'Puri::Desktop::DraftLauncher' do
  it "gives GTK's own reason when the draft can't be opened, a Gio::IOError included" do
    answers = []
    Puri::Desktop::DraftLauncher.open('file:///nonexistent/event.ics', nil) { answers << _1 }
    wait_until('GTK answered') { answers.any? }
    assert_equal 1, answers.size
    refute_empty answers.first
  end
end
