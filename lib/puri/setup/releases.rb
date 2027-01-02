# frozen_string_literal: true

require 'net/http'
require 'openssl'
require 'uri'

module Puri
  module Setup
    # Whether a newer Puri is out than the one that runs, asked of GitHub at the start and then once a
    # day (`D_release_check`):
    #
    #   releases = Releases.new
    #   releases.on_changed { |release| show(release) }   # on a thread of its own
    #   releases.start
    #   releases.newer   # => Release(version: "0.2", page: "https://github.com/…/releases/latest"), or nil
    #   releases.close
    #
    # It takes a version number and nothing else; the page is a fixed address. A failure is printed, and it
    # asks again within the hour. Thread-safe.
    class Releases
      # @return [String] the newest release's page: GitHub redirects it to the page of that release's tag
      LATEST = 'https://github.com/mvysny/puri/releases/latest'

      # @return [Integer] seconds an answer counts
      DAY = 24 * 3600

      # @return [Integer] seconds between two looks at whether to ask
      TICK = 3600

      # @return [Integer] seconds to connect, and again to read
      TIMEOUT = 30

      # Goes on while the computer is suspended, which the monotonic clock and `sleep` don't.
      #
      # @return [Proc] seconds
      BOOTTIME = -> { Process.clock_gettime(Process::CLOCK_BOOTTIME) }

      # A release's tag; one of a pre-release isn't told of.
      #
      # @return [Regexp]
      TAG = %r{/releases/tag/(\d{1,4}\.\d{1,4}(?:\.\d{1,4})?)\z}

      # @return [Puri::Protocol::Release, nil]
      attr_reader :newer

      # @param installed [String] the version that runs
      # @param latest [String] see {LATEST}
      # @param tick [Float] see {TICK}
      # @param clock [Proc] see {BOOTTIME}
      def initialize(installed: VERSION, latest: LATEST, tick: TICK, clock: BOOTTIME)
        @installed = Gem::Version.new(installed)
        @latest = latest
        @tick = tick
        @clock = clock
      end

      # Before {#start}.
      #
      # @yieldparam release [Puri::Protocol::Release, nil] what {#newer} is now
      # @yieldreturn [void]
      # @return [void]
      def on_changed(&listener)
        @listener = listener
      end

      # Returns at once.
      #
      # @return [void]
      def start
        @thread = Thread.new do
          loop do
            look if @answered.nil? || @clock.call - @answered >= DAY
            sleep @tick
          end
        end
      end

      # @return [void]
      def close
        @thread&.kill&.join
      end

      private

      # @return [void]
      def look
        version = newest
        @answered = @clock.call
        found = Protocol::Release.new(version:, page: @latest) if version && Gem::Version.new(version) > @installed
        return if found == @newer

        @newer = found
        @listener&.call(found)
      rescue StandardError => e # or the thread would end, and never ask again
        warn "puri: can't look for a newer release: #{e.message}"
      end

      # @return [String, nil] nil before the first release, when GitHub redirects to the empty list
      def newest
        uri = URI(@latest)
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https', open_timeout: TIMEOUT,
                                                       read_timeout: TIMEOUT) do |http|
          http.head(uri.request_uri, 'User-Agent' => USER_AGENT)
        end
        to = response['Location'] or raise "#{uri.host} answered HTTP #{response.code}, and names no release"
        to[TAG, 1] || (raise "#{to} names no version" unless to.end_with?('/releases'))
      end
    end
  end
end
