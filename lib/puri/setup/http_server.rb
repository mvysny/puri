# frozen_string_literal: true

require 'net/http'
require 'uri'

module Puri
  module Setup
    # A server the config gives a `url`, for {ModelServer} and {TranscriptionServer} to ask, whatever
    # goes wrong put in words the user can read:
    #
    #   http = HttpServer.new('http://192.168.122.1:9081/v1', api_key: 'k3y')
    #   http.get('/v1/models')                                          # => a Net::HTTPResponse
    #   http.post('/v1/audio/transcriptions', { 'model' => 'whisper-1' })
    #   raise HttpServer::Error, http.refusal(response) if http.refused?(response)
    #
    # Immutable.
    class HttpServer
      # Raised when the server can't be asked, its message what the user reads after a colon:
      # "connection refused".
      class Error < StandardError; end

      # @return [Integer] seconds to connect, and again to read
      TIMEOUT = 5

      # @return [Array<String>] the statuses that refuse a key, or the lack of one
      REFUSED = %w[401 403].freeze

      # @param url [String] as the config has it, with or without `/v1`
      # @param api_key [String, nil]
      def initialize(url, api_key: nil)
        @root = url.strip.chomp('/').delete_suffix('/v1')
        @api_key = api_key
        freeze
      end

      # @param path [String] below the server's root
      # @return [Net::HTTPResponse] whatever its status
      # @raise [Puri::Setup::HttpServer::Error]
      def get(path) = send_request(Net::HTTP::Get, path)

      # @param path [String] below the server's root
      # @param fields [Hash{String => String}] of a multipart form
      # @return [Net::HTTPResponse] whatever its status
      # @raise [Puri::Setup::HttpServer::Error]
      def post(path, fields)
        send_request(Net::HTTP::Post, path) { _1.set_form(fields.to_a, 'multipart/form-data') }
      end

      # @param response [Net::HTTPResponse]
      # @return [Boolean] whether the key is what's wrong
      def refused?(response) = REFUSED.include?(response.code)

      # @param response [Net::HTTPResponse] not a success
      # @return [String] what the user reads of it; a redirect, which Puri doesn't follow, with where to
      def refusal(response)
        unless refused?(response)
          to = ", a redirect to #{response['Location']}" if response['Location']
          return "it answered #{response.code} #{response.message}#{to}"
        end

        @api_key ? 'it refused the key it was given' : 'it wants a key, and Puri has none for it'
      end

      private

      # @param verb [Class] a Net::HTTPRequest
      # @param path [String]
      # @yieldparam request [Net::HTTPRequest] to fill in
      # @yieldreturn [void]
      # @return [Net::HTTPResponse]
      # @raise [Puri::Setup::HttpServer::Error]
      def send_request(verb, path)
        uri = URI("#{@root}#{path}")
        raise Error, "its address doesn't start with http:// or https://" unless uri.is_a?(URI::HTTP) && uri.host

        request = verb.new(uri)
        request['Authorization'] = "Bearer #{@api_key}" if @api_key
        yield request if block_given?
        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https',
                                            open_timeout: TIMEOUT, read_timeout: TIMEOUT) { _1.request(request) }
      rescue URI::InvalidURIError
        raise Error, "its address isn't one"
      rescue Net::OpenTimeout, Net::ReadTimeout
        raise Error, "it didn't answer in #{TIMEOUT} seconds"
      rescue SystemCallError => e
        raise Error, SystemCallError.new(nil, e.errno).message.downcase # without Net::HTTP's wrapping
      rescue SocketError, IOError, OpenSSL::SSL::SSLError => e
        raise Error, e.message
      rescue Net::HTTPBadResponse, Net::HTTPHeaderSyntaxError
        raise Error, "what answers there isn't a web server"
      end
    end
  end
end
