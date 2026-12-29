# frozen_string_literal: true

module Puri
  module Desktop
    # Desktop's one door to Core: the {Protocol::Backend} methods, forwarded, and Core's events,
    # handed to subscribers on the GTK main loop. Components call it and subscribe to it
    # themselves; there is no controller.
    #
    #   client = BackendClient.new(core)
    #   core_listener = ->(event) { client.deliver(event) }       # Core's side, any thread
    #   client.subscribe { |event| show(event) }                  # in a component
    #   id = client.ask(nil, 'hi')
    #
    # The way there and back is {Connection}'s.
    #
    # Main-loop-confined, with exceptions.
    class BackendClient
      include Protocol::Backend

      # @param backend [Puri::Protocol::Backend] Core, or anything that answers like it
      def initialize(backend)
        @connection = Connection.new(backend)
      end

      # (see Puri::Protocol::Backend#ask)
      def ask(conversation, text) = call(:ask, conversation, text)

      # (see Puri::Protocol::Backend#cancel)
      def cancel(conversation) = command(:cancel, conversation)

      # (see Puri::Protocol::Backend#answer)
      def answer(conversation, confirmation, approved) = command(:answer, conversation, confirmation, approved)

      # (see Puri::Protocol::Backend#list_conversations)
      def list_conversations = call(:list_conversations)

      # (see Puri::Protocol::Backend#load_conversation)
      def load_conversation(conversation) = call(:load_conversation, conversation)

      # (see Puri::Protocol::Backend#list_models)
      def list_models = call(:list_models)

      # (see Puri::Protocol::Backend#select_model)
      def select_model(conversation, model) = command(:select_model, conversation, model)

      # (see Puri::Protocol::Backend#delete_conversation)
      def delete_conversation(conversation) = command(:delete_conversation, conversation)

      # (see Puri::Protocol::Backend#event_file)
      def event_file(uri) = call(:event_file, uri)

      # (see Puri::Protocol::Backend#stage_handoff)
      def stage_handoff(uri) = call(:stage_handoff, uri)

      # (see Puri::Protocol::Backend#dictation_available?)
      def dictation_available? = call(:dictation_available?)

      # (see Puri::Protocol::Backend#toggle_dictation)
      def toggle_dictation = command(:toggle_dictation)

      # (see Puri::Protocol::Backend#cancel_dictation)
      def cancel_dictation = command(:cancel_dictation)

      # (see Puri::Desktop::Connection#subscribe)
      def subscribe(&) = @connection.subscribe(&)

      # (see Puri::Desktop::Connection#deliver)
      def deliver(event) = @connection.deliver(event)

      private

      # (see Puri::Desktop::Connection#call)
      def call(method, *args) = @connection.call(method, *args)

      # (see Puri::Desktop::Connection#command)
      def command(method, *args) = @connection.command(method, *args)
    end
  end
end
