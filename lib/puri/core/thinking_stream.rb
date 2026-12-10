# frozen_string_literal: true

module Puri
  module Core
    # One round of the model's thinking as it streams in, as the {Protocol::Thinking} that shows
    # it, timed from its first delta:
    #
    #   stream = ThinkingStream.new
    #   stream.append('The user asks')   # => Thinking(label: "Thinking for 0 s (3 words)", done: false, …)
    #   stream.close                     # => Thinking(label: "Thought for 14 s", done: true, …)
    #   stream.finish(final)             # the same, with the round's final text
    #   ThinkingStream.done(text, seconds: 14.2)   # a saved one; seconds nil reads "Thought"
    #
    # The blocks' ids are nil. A delta after {#close} still lands, and the block stays done.
    #
    # While it streams the label counts words: nothing says the tokens until the round ends.
    class ThinkingStream
      # @param clock [Proc] zero-arg → monotonic seconds as a `Float`; a spec's seam
      def initialize(clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
        @clock = clock
        @started = clock.call
        @text = +''
        @seconds = nil
      end

      # @return [Float, nil] how long the round thought; nil until {#close}
      attr_reader :seconds

      # @return [Boolean]
      def closed? = !@seconds.nil?

      # @param delta [String]
      # @return [Puri::Protocol::Thinking]
      def append(delta)
        @text << delta
        block
      end

      # Stops the clock: the model has moved on.
      #
      # @return [Puri::Protocol::Thinking] done
      def close
        @seconds ||= @clock.call - @started
        block
      end

      # @param text [String] the round's final text, which the deltas need not add up to
      # @return [Puri::Protocol::Thinking] done
      def finish(text)
        @text = text.dup
        close
      end

      # @param text [String]
      # @param seconds [Float, nil] how long it took; nil when unknown
      # @return [Puri::Protocol::Thinking] done, id nil
      def self.done(text, seconds:)
        label = seconds ? "Thought for #{[seconds.round, 1].max} s" : 'Thought'
        Protocol::Thinking.new(id: nil, label:, paragraphs: paragraphs(text), done: true)
      end

      # @param text [String]
      # @return [Array<String>] split at blank lines, each stripped
      def self.paragraphs(text) = text.split(/\n[ \t]*\n/).map(&:strip).reject(&:empty?)

      private

      # @return [Puri::Protocol::Thinking]
      def block
        return self.class.done(@text, seconds: @seconds) if closed?

        words = @text.scan(/\S+/).size
        label = "Thinking for #{(@clock.call - @started).floor} s (#{words} #{words == 1 ? 'word' : 'words'})"
        Protocol::Thinking.new(id: nil, label:, paragraphs: self.class.paragraphs(@text), done: false)
      end
    end
  end
end
