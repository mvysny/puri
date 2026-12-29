# frozen_string_literal: true

require 'json'

module Puri
  module Setup
    # The server the config's `dictation` names, asked whether it would take a clip:
    #
    #   TranscriptionServer.new('http://127.0.0.1:8081').try('whisper-1')   # => nil, or raises why not
    #
    # It's sent the request a clip goes in, without the clip, so nothing is transcribed: `whisper-server`
    # answers 400 where it would take a clip, and 404 on another path (`R_whisper_server`). Any other
    # refusal of the request itself passes too, as servers differ in how they put it: whisper-server 1.8
    # as a 200 with a JSON error, and a 500 with one may be no more than the missing clip. A redirect
    # doesn't pass, as a clip isn't sent on, nor does a web page, which would be typed as the clip's text.
    class TranscriptionServer
      # @return [String] where {Core::Dictation::Transcriber} posts a clip
      PATH = '/v1/audio/transcriptions'

      # @param url [String] as the config has it, with or without `/v1`
      # @param api_key [String, nil]
      def initialize(url, api_key: nil)
        @http = HttpServer.new(url, api_key:)
      end

      # @param model [String] what the request names
      # @return [void]
      # @raise [Puri::Setup::HttpServer::Error] saying why it would take none
      def try(model)
        response = @http.post(PATH, { 'model' => model })
        case response
        when Net::HTTPNotFound, Net::HTTPMethodNotAllowed then raise HttpServer::Error, "it has no #{PATH}"
        when Net::HTTPSuccess
          raise HttpServer::Error, "its answer to #{PATH} isn't a transcription server's" unless json(response)
        when Net::HTTPInternalServerError
          raise HttpServer::Error, @http.refusal(response) unless json(response)&.key?('error')
        when Net::HTTPUnauthorized, Net::HTTPForbidden, Net::HTTPRedirection, Net::HTTPServerError
          raise HttpServer::Error, @http.refusal(response)
        end
      end

      private

      # @param response [Net::HTTPResponse]
      # @return [Hash{String => Object}, nil] its body; nil when that's no JSON object
      def json(response)
        json = JSON.parse(response.body.to_s)
        json if json.is_a?(Hash)
      rescue JSON::ParserError
        nil # a web page, say, which the caller words for the user
      end
    end
  end
end
