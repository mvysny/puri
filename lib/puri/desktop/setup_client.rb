# frozen_string_literal: true

module Puri
  module Desktop
    # Desktop's door to the settings and the checks, as {BackendClient} is to Core: the
    # {Protocol::SetupBackend} methods, forwarded, and its events, handed to subscribers on the GTK
    # main loop.
    #
    #   client = SetupClient.new(backend)
    #   client.subscribe { |event| show(event.checks) if event.is_a?(Protocol::ChecksChanged) }
    #   client.check
    #
    # Main-loop-confined, with exceptions.
    class SetupClient
      include Protocol::SetupBackend

      # @param backend [Puri::Protocol::SetupBackend]
      def initialize(backend)
        @connection = Connection.new(backend)
      end

      # (see Puri::Protocol::SetupBackend#load_settings)
      def load_settings = @connection.call(:load_settings)

      # (see Puri::Protocol::SetupBackend#save_settings)
      def save_settings(settings) = @connection.call(:save_settings, settings)

      # (see Puri::Protocol::SetupBackend#test_server)
      def test_server(server) = @connection.command(:test_server, server)

      # (see Puri::Protocol::SetupBackend#check)
      def check = @connection.command(:check)

      # (see Puri::Protocol::SetupBackend#fix)
      def fix(check) = @connection.command(:fix, check)

      # (see Puri::Protocol::SetupBackend#cancel_fix)
      def cancel_fix(check) = @connection.command(:cancel_fix, check)

      # (see Puri::Desktop::Connection#subscribe)
      def subscribe(&) = @connection.subscribe(&)

      # (see Puri::Desktop::Connection#unsubscribe)
      def unsubscribe(listener) = @connection.unsubscribe(listener)

      # (see Puri::Desktop::Connection#deliver)
      def deliver(event) = @connection.deliver(event)
    end
  end
end
