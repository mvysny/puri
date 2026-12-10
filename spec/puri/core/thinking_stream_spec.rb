# frozen_string_literal: true

RSpec.describe Puri::Core::ThinkingStream do
  let(:now) { [100.0] }
  let(:stream) { described_class.new(clock: -> { now.first }) }

  it 'counts the words and the seconds while it streams' do
    first = stream.append('The user')
    assert_equal Puri::Protocol::Thinking.new(id: nil, label: 'Thinking for 0 s (2 words)', paragraphs: ['The user'],
                                              done: false), first
    now[0] = 103.7
    assert_equal 'Thinking for 3 s (4 words)', stream.append(' asks about').label
    assert_equal 'Thinking for 0 s (1 word)', described_class.new(clock: -> { now.first }).append('Hm').label
  end

  it 'splits the text at blank lines, so only the last paragraph grows' do
    stream.append("\nThe user asks.\n \nI should")
    assert_equal ['The user asks.', 'I should search'], stream.append(' search').paragraphs
  end

  it 'says how long it thought once closed, and stays done' do
    stream.append('The user asks.')
    now[0] = 114.4
    assert_equal Puri::Protocol::Thinking.new(id: nil, label: 'Thought for 14 s', paragraphs: ['The user asks.'],
                                              done: true), stream.close
    now[0] = 120.0
    assert_equal 'Thought for 14 s', stream.append(' More.').label
    assert_in_delta 14.4, stream.seconds
  end

  it 'takes the final text whole' do
    stream.append('The user asks')
    now[0] = 102.0
    final = stream.finish("The user asks.\n\nI should search.")
    assert_equal ['The user asks.', 'I should search.'], final.paragraphs
    assert final.done
    assert_equal 'Thought for 2 s', final.label
  end

  it 'never says it thought for no time, and reads untimed without seconds' do
    assert_equal 'Thought for 1 s', described_class.done('Hm.', seconds: 0.2).label
    assert_equal 'Thought', described_class.done('Hm.', seconds: nil).label
  end
end
