# frozen_string_literal: true

require 'net/http'
require 'openssl'
require 'uri'

module Puri
  module Core
    # Waits for a llama-server that is still loading its model, or downloading it: both it and Puri
    # start at login, and a question asked before it's done would only fail.
    #
    #   ModelLoad.new('http://127.0.0.1:8080/v1').wait(cancellable) { show('Starting the model…') }
    #
    # `/health` says so, without the key (`R_llama_loading`). Any other answer, or none, ends the
    # wait at once: a stopped server, a hosted one and a router all leave the turn to find out. No
    # timeout: a first download takes as long as it takes, a server that gives up stops answering,
    # and the user can cancel.
    class ModelLoad
      # @return [Logger]
      LOGGER = Pikuri.logger_for('ModelLoad')
      private_constant :LOGGER

      # @return [Float] seconds between two looks
      POLL = 0.5

      # @return [String] what `/health`'s 503 carries while it loads; a proxy's 503 doesn't
      LOADING = 'Loading model'

      # @return [Integer] seconds to connect
      OPEN_TIMEOUT = 2

      # @return [Integer] seconds to read
      READ_TIMEOUT = 5

      # @param api_base [String, nil] a transport's, with or without `/v1`
      def initialize(api_base)
        # The gem's own rule for the server's root, which leaves a spec's `.invalid` host undialed.
        props = Pikuri::Conversations::Probe::Detector.props_url(api_base)
        @health = props && URI(props.sub(%r{/props\z}, '/health'))
      end

      # Returns once the model is loaded, or the server says anything else; a cancel ends the wait
      # too, raising nothing.
      #
      # @param cancellable [Pikuri::Agent::Control::Cancellable]
      # @yield once, when there is a load to wait for
      # @yieldreturn [void]
      # @return [void]
      def wait(cancellable)
        return unless loading?

        LOGGER.info("waiting for #{@health.host}:#{@health.port} to load its model")
        yield
        sleep POLL while !cancellable.cancelled? && loading?
      end

      private

      # @return [Boolean]
      def loading?
        return false unless @health

        response = Net::HTTP.start(@health.host, @health.port, use_ssl: @health.scheme == 'https',
                                                               open_timeout: OPEN_TIMEOUT,
                                                               read_timeout: READ_TIMEOUT) do |http|
          http.get(@health.request_uri)
        end
        response.is_a?(Net::HTTPServiceUnavailable) && response.body.to_s.include?(LOADING)
      rescue SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError => e
        LOGGER.debug("no answer from #{@health}: #{e.class}: #{e.message}")
        false
      end
    end
  end
end
