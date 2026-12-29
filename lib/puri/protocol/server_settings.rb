# frozen_string_literal: true

module Puri
  module Protocol
    # One model server of the {Settings}, and what {SetupBackend#test_server} tests.
    #
    #   ServerSettings.new(url: 'http://127.0.0.1:8080')   # its id comes from Settings#with_server
    #
    # @!attribute [r] id
    #   @return [String, nil] what a {ModelSettings#server} names, never shown; nil until it has one
    # @!attribute [r] url
    #   @return [String, nil] its address, with or without `/v1`
    # @!attribute [r] api_key
    #   @return [String, nil] nil for a server that needs none
    # @!attribute [r] max_concurrent_requests
    #   @return [Integer, nil] kept as the file has it; no window shows it
    class ServerSettings < Data.define(:id, :url, :api_key, :max_concurrent_requests)
      # @param url [String, nil]
      # @param id [String, nil]
      # @param api_key [String, nil]
      # @param max_concurrent_requests [Integer, nil]
      def initialize(url:, id: nil, api_key: nil, max_concurrent_requests: nil) = super
    end
  end
end
