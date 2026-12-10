# frozen_string_literal: true

RSpec.describe Puri::Core::ThinkingLog do
  it 'times a thought by its text, and again from what it saved' do
    log = described_class.new
    assert_empty log
    log.record("The user asks.\n\nI should search.", 14.237)
    assert_equal 14.2, log.seconds("The user asks.\n\nI should search.")
    assert_nil log.seconds('Something else.')

    saved = JSON.parse(JSON.generate(log.to_h))
    assert_equal 14.2, described_class.new(saved:).seconds("The user asks.\n\nI should search.")
  end

  it 'starts afresh from what it cannot read' do
    assert_empty described_class.new(saved: { 'a1' => 'soon' })
  end
end
