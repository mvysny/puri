# frozen_string_literal: true

module Puri
  module Protocol
    # Event: what a server answered to {SetupBackend#test_server}.
    #
    #   ServerTested.new(server:, models: ['Ornith-1.5', 'Qwen3.5-4B'], mistake: nil)
    #   ServerTested.new(server:, models: [], mistake: 'connection refused')
    #
    # @!attribute [r] server
    #   @return [Puri::Protocol::ServerSettings] as it was asked about, which tells a late answer apart
    # @!attribute [r] models
    #   @return [Array<String>] each model's id, in the server's order
    # @!attribute [r] mistake
    #   @return [String, nil] why it has no list, to read after a colon; nil when it answered
    class ServerTested < Data.define(:server, :models, :mistake)
    end
  end
end
