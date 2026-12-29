# frozen_string_literal: true

module Puri
  module Setup
    # The server the config's `dictation` names, asked whether it would take a clip:
    #
    #   TranscriptionServer.new('http://127.0.0.1:8081').try('whisper-1')   # => nil, or raises why not
    #
    # It's sent the request a clip goes in, without the clip, so nothing is transcribed: `whisper-server`
    # answers 400 where it would take a clip, and 404 on another path (`R_whisper_server`). Any other
    # refusal of the request itself passes too, as servers differ in how they put it.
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
        raise HttpServer::Error, @http.refusal(response) if @http.refused?(response) || response.code.start_with?('5')
        raise HttpServer::Error, "it has no #{PATH}" if %w[404 405].include?(response.code)
      end
    end
  end
end
