# frozen_string_literal: true

module Puri
  module Protocol
    # Transcript block: what the model thought before its next step, one per round of thinking,
    # drawn collapsed to its label until the user opens it. While it streams, Core re-sends it
    # whole with each delta, as a {Reply}.
    #
    #   Thinking.new(id: 'b2', label: 'Thinking for 3 s (9 words)',
    #                paragraphs: ['The user asks about avocados.', 'I should search'], done: false)
    #   Thinking.new(id: 'b2', label: 'Thought for 14 s',
    #                paragraphs: ['The user asks about avocados.', 'I should search the web.'], done: true)
    #
    # @!attribute [r] id
    #   @return [String] unique within its conversation
    # @!attribute [r] label
    #   @return [String] the line it shows collapsed, worded by Core
    # @!attribute [r] paragraphs
    #   @return [Array<String>] plain text, never markup; only the last one grows while it streams
    # @!attribute [r] done
    #   @return [Boolean] whether the round is over
    class Thinking < Data.define(:id, :label, :paragraphs, :done)
      include Block
    end
  end
end
