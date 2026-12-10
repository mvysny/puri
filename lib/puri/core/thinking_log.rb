# frozen_string_literal: true

require 'digest'

module Puri
  module Core
    # How long each of one conversation's rounds of thinking took, by its text, saved with the
    # conversation, so a reloaded one still reads "Thought for 14 s":
    #
    #   log = ThinkingLog.new
    #   log.record(text, 14.2)
    #   log.seconds(text)                       # => 14.2; nil for a thought it never timed
    #   store.save(…, extra: { 'thinking' => log.to_h })
    #   ThinkingLog.new(saved: entry.extra['thinking'])
    #
    # Thread-safe.
    class ThinkingLog
      # @return [Logger]
      LOGGER = Pikuri.logger_for('ThinkingLog')

      # @param saved [Object] what {#to_h} saved, as `meta.json` read it back; nil for a new
      #   conversation. One that doesn't read is logged and dropped.
      def initialize(saved: nil)
        @lock = Mutex.new
        @seconds = {}
        load(saved) if saved
      end

      # @param text [String] the round's final text
      # @param seconds [Float]
      # @return [void]
      def record(text, seconds)
        @lock.synchronize { @seconds[key(text)] = seconds.round(1) }
      end

      # @param text [String] a round's final text, live or saved
      # @return [Float, nil]
      def seconds(text) = @lock.synchronize { @seconds[key(text)] }

      # @return [Boolean] whether it holds nothing to save
      def empty? = @lock.synchronize { @seconds.empty? }

      # @return [Hash{String => Float}] JSON-able, for `meta.json`
      def to_h = @lock.synchronize { @seconds.dup }

      private

      # @param saved [Object]
      # @return [void]
      def load(saved)
        saved.each { |key, seconds| @seconds[String(key)] = Float(seconds) }
      rescue StandardError => e
        LOGGER.warn("can't read the saved thinking times, starting afresh: #{e.class}: #{e.message}")
        @seconds.clear
      end

      # @param text [String]
      # @return [String]
      def key(text) = Digest::SHA256.hexdigest(text)[0, 24]
    end
  end
end
