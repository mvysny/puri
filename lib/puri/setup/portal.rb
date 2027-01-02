# frozen_string_literal: true

require 'dbus'

module Puri
  module Setup
    # The desktop's portals, which do for a Flatpak what its sandbox can't, asking the user where
    # that is theirs to decide:
    #
    #   Portal.open do |portal|
    #     code, results = portal.request('Background', 'RequestBackground', '', { 'autostart' => ['b', true] })
    #     # => [0, { "background" => true, "autostart" => true }]
    #     portal.on_signal('GlobalShortcuts', 'Activated') { |session, id, time, options| … }
    #     portal.listen      # runs the blocks, until the thread is killed
    #   end
    #
    # One connection to the session bus, and what the portals hold for it, such as a shortcut, goes
    # with it. For one thread: ruby-dbus' connection isn't safe to share.
    class Portal
      # Raised when the desktop has no such portal, or the bus is gone.
      class Error < StandardError; end

      # @return [String]
      NAME = 'org.freedesktop.portal.Desktop'

      # @return [String]
      PATH = '/org/freedesktop/portal/desktop'

      # @param address [String, nil] the session bus's; nil for the user's own
      # @yieldparam portal [Puri::Setup::Portal]
      # @yieldreturn [Object]
      # @return [Object] the block's
      # @raise [Puri::Setup::Portal::Error]
      def self.open(address = nil)
        # Not ruby-dbus' ASessionBus.session_bus_address: without DISPLAY it raises NoMethodError.
        address ||= ENV.fetch('DBUS_SESSION_BUS_ADDRESS') { raise Error, 'DBUS_SESSION_BUS_ADDRESS is unset' }
        bus = DBus::BusConnection.new(address)
        yield new(bus)
      rescue DBus::Error, SystemCallError, NotImplementedError, EOFError => e
        raise Error, e.message
      ensure
        bus&.message_queue&.socket&.close
      end

      # @param bus [DBus::BusConnection]
      def initialize(bus)
        @bus = bus
        @requests = 0
      end

      # Calls a method that answers later, with a `Response`, and waits for that: as long as the user
      # takes, when it asks them.
      #
      # @param portal [String] without its `org.freedesktop.portal.`
      # @param method [String]
      # @param args [Array<Object>] all but the last, the options
      # @param options [Hash{String => Array(String, Object)}] each with its D-Bus type
      # @return [Array(Integer, Hash{String => Object})] 0 when it's done, 1 or 2 when the user or the
      #   desktop refused; and the results
      def request(portal, method, *args, options)
        token = "puri#{@requests += 1}"
        answer = nil
        rule = "type='signal',interface='org.freedesktop.portal.Request',member='Response'," \
               "path='#{PATH}/request/#{sender}/#{token}'"
        @bus.add_match(rule) { answer = _1.params }
        call(portal, method, *args, options.merge('handle_token' => ['s', token]))
        process until answer
        @bus.remove_match(rule)
        answer
      end

      # @param portal [String] without its `org.freedesktop.portal.`
      # @param name [String]
      # @yieldparam params [Array<Object>] the signal's
      # @yieldreturn [void]
      # @return [void]
      def on_signal(portal, name)
        @bus.add_match("type='signal',interface='org.freedesktop.portal.#{portal}',member='#{name}'") do |signal|
          yield(*signal.params)
        end
      end

      # Runs {#on_signal}'s blocks as the signals come. Never returns.
      #
      # @return [void]
      def listen
        loop { process }
      end

      # Does what `gapplication launch` does, over this connection.
      #
      # @param app [String] the app's id
      # @param token [String, nil] what lets its window take the focus
      # @return [void]
      # @raise [DBus::Error]
      def activate(app, token)
        @bus[app]["/#{app.tr('.', '/')}"]['org.freedesktop.Application']
          .Activate(token ? { 'activation-token' => ['s', token] } : {})
      end

      private

      # @return [String] this connection, as the portals have it in a request's path
      def sender = @bus.unique_name.delete(':').tr('.', '_')

      # @param portal [String]
      # @param method [String]
      # @param args [Array<Object>]
      # @return [Object]
      def call(portal, method, *args)
        @bus[NAME][PATH]["org.freedesktop.portal.#{portal}"].public_send(method, *args)
      end

      # @return [void]
      def process = @bus.process(@bus.message_queue.pop)
    end
  end
end
