# frozen_string_literal: true

require 'json'
require 'net/http'
require 'openssl'
require 'uri'

module Puri
  module Core
    # Waits for a llama-server that is still loading its model, or downloading it, and has a
    # router load the one it's asked for: a question asked before that would fail, or show nothing
    # until it's done.
    #
    #   load = ModelLoad.new('http://127.0.0.1:8080/v1', model: 'Ornith-1.5', api_key: 'k3y')
    #   load.wait(cancellable) { |percent| show(percent ? "Downloading, #{percent}%" : 'Starting') }
    #
    # A server of one model says so in `/health`, without the key (`R_llama_loading`), a router in
    # its list of models (`R_llama_router_loading`). Any other answer, or none, ends the wait at
    # once: a stopped server and a hosted one leave the turn to find out. No timeout: a first
    # download takes as long as it takes, a server that gives up stops answering, and the user can
    # cancel.
    #
    # == Implementation details
    #
    # A router loads a model for whoever asks for it, so the wait holds a `/props` request open and
    # reads the list beside it. Not `POST /models/load`: at the router's limit of loaded models that
    # one fails, where a request waits its turn and has another model unloaded.
    class ModelLoad
      # Raised when a router says that it couldn't load the model, its message what the user reads
      # after a colon.
      class Error < StandardError; end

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
      # @param model [String, nil] what a router is asked to load; nil only waits for a server of one
      # @param api_key [String, nil]
      def initialize(api_base, model: nil, api_key: nil)
        # The gem's own rule for the server's root, which leaves a spec's `.invalid` host undialed.
        @root = Pikuri::Conversations::Probe::Detector.props_url(api_base)&.delete_suffix('/props')
        @model = model
        @api_key = api_key
      end

      # Returns once the model is loaded, or the server says anything else; a cancel ends the wait
      # too, raising nothing.
      #
      # @param cancellable [Pikuri::Agent::Control::Cancellable]
      # @yield when there is a load to wait for, and again each time the percentage changes
      # @yieldparam percent [Integer, nil] how much a router has downloaded; nil while it loads, and
      #   for a server of one model, which doesn't say
      # @yieldreturn [void]
      # @return [void]
      # @raise [Error] when a router couldn't load it
      def wait(cancellable, &)
        health = @root && get('/health')
        if loading?(health)
          log_wait
          yield nil
          sleep POLL while !cancellable.cancelled? && loading?(get('/health'))
        elsif @model && health.is_a?(Net::HTTPSuccess) && %w[unloaded loading].include?(status(listed))
          log_wait
          yield nil
          load_on_router(cancellable, &)
        end
      end

      private

      # @return [void]
      def log_wait = LOGGER.info("waiting for #{@root} to load #{@model || 'its model'}")

      # @param health [Net::HTTPResponse, nil]
      # @return [Boolean]
      def loading?(health) = health.is_a?(Net::HTTPServiceUnavailable) && health.body.to_s.include?(LOADING)

      # Asks again when something between the two, a proxy say, drops the request and the router is
      # still loading.
      #
      # @param cancellable [Pikuri::Agent::Control::Cancellable]
      # @yieldparam percent [Integer, nil]
      # @yieldreturn [void]
      # @return [void]
      # @raise [Error]
      def load_on_router(cancellable, &)
        loop do
          answer = request_model(cancellable, &)
          raise Error, failure(answer) if answer.is_a?(Net::HTTPInternalServerError)
          return if answer.is_a?(Net::HTTPSuccess) || cancellable.cancelled? || status(listed) != 'loading'

          sleep POLL
        end
      end

      # @param cancellable [Pikuri::Agent::Control::Cancellable]
      # @yieldparam percent [Integer, nil]
      # @yieldreturn [void]
      # @return [Net::HTTPResponse, nil] the router's answer, which comes once the model is loaded or
      #   has failed to; nil for none, a cancel, or a router that stopped answering
      def request_model(cancellable)
        request = Thread.new { get("/props?#{URI.encode_www_form(model: @model)}", read_timeout: nil) }
        shown = nil
        until request.join(POLL)
          return if cancellable.cancelled? || (entry = listed).nil?

          percent = downloaded(entry)
          yield percent unless percent == shown
          shown = percent
        end
        request.value
      ensure
        request&.kill
      end

      # @return [Hash{String => Object}, nil] the model's entry in the server's list; nil when it
      #   isn't there, or there is no such list
      def listed
        response = get('/v1/models')
        return unless response.is_a?(Net::HTTPSuccess)

        json = JSON.parse(response.body)
        data = json['data'] if json.is_a?(Hash)
        return unless data.is_a?(Array)

        data.grep(Hash).find { _1['id'] == @model || Array(_1['aliases']).include?(@model) }
      rescue JSON::ParserError => e
        LOGGER.debug("no list of models at #{@root}: #{e.message}")
        nil
      end

      # @param entry [Hash{String => Object}, nil]
      # @return [String, nil] nil for anything but a router's
      def status(entry)
        status = entry && entry['status']
        status['value'] if status.is_a?(Hash)
      end

      # @param entry [Hash{String => Object}]
      # @return [Integer, nil] the percentage of all its files; nil when it downloads none
      def downloaded(entry)
        progress = entry['progress']
        return unless progress.is_a?(Hash)

        files = progress.values.grep(Hash)
        done, total = %w[done total].map { |key| files.sum { _1[key].to_i } }
        done * 100 / total if total.positive?
      end

      # @param answer [Net::HTTPResponse]
      # @return [String]
      def failure(answer)
        error = JSON.parse(answer.body.to_s)
        error = error['error'] if error.is_a?(Hash)
        reason = error['message'] if error.is_a?(Hash)
        "the server at #{@root} couldn't load #{@model}#{" (#{reason})" if reason}. Its log says why."
      rescue JSON::ParserError
        "the server at #{@root} couldn't load #{@model}. Its log says why."
      end

      # @param path [String]
      # @param read_timeout [Integer, nil] seconds; nil for no limit
      # @return [Net::HTTPResponse, nil] nil when there is none
      def get(path, read_timeout: READ_TIMEOUT)
        uri = URI("#{@root}#{path}")
        headers = @api_key && path != '/health' ? { 'Authorization' => "Bearer #{@api_key}" } : {}
        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https', open_timeout: OPEN_TIMEOUT,
                                            read_timeout:, max_retries: 0) { _1.get(uri.request_uri, headers) }
      rescue SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError => e
        LOGGER.debug("no answer from #{@root}#{path}: #{e.class}: #{e.message}")
        nil
      end
    end
  end
end
