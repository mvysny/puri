# frozen_string_literal: true

module Puri
  module Protocol
    # One model of the {Settings}, on one of its servers.
    #
    #   model = ModelSettings.new(server: 's1', model: 'Qwen3.5-4B', params: '{"top_k":20}')
    #   model.pick(server: 's1', model: 'Qwen3.5-4B', thinking: false).params   # => '{"top_k":20}'
    #   model.pick(server: 's1', model: 'Ornith-1.5', thinking: true).params    # => nil
    #
    # @!attribute [r] server
    #   @return [String] a {ServerSettings#id}, perhaps of a server deleted since
    # @!attribute [r] model
    #   @return [String] its id on that server
    # @!attribute [r] thinking
    #   @return [Boolean] whether it thinks before it answers
    # @!attribute [r] context_window
    #   @return [Integer, nil] kept as the file has it; no window shows it
    # @!attribute [r] params
    #   @return [String, nil] the file's sampling numbers, as JSON; no window shows them
    class ModelSettings < Data.define(:server, :model, :thinking, :context_window, :params)
      # @param server [String]
      # @param model [String]
      # @param thinking [Boolean]
      # @param context_window [Integer, nil]
      # @param params [String, nil]
      def initialize(server:, model:, thinking: true, context_window: nil, params: nil) = super

      # What the user picked in place of this one. Another model drops {#params} and
      # {#context_window}, which were this one's.
      #
      # @param server [String]
      # @param model [String]
      # @param thinking [Boolean]
      # @return [Puri::Protocol::ModelSettings]
      def pick(server:, model:, thinking:)
        return with(server:, thinking:) if model == self.model

        ModelSettings.new(server:, model:, thinking:)
      end
    end
  end
end
