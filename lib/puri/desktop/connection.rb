# frozen_string_literal: true

module Puri
  module Desktop
    # The way to a backend and back, which {BackendClient} and {SetupClient} each put their methods
    # on: every argument, result and event goes through {Protocol.round_trip}, so Desktop never holds
    # a Ruby object of the other side's, and a D-Bus connection could take this one's place.
    #
    # == Implementation details
    #
    # Never unsubscribe on a widget's `destroy`: GTK also emits it while Ruby's GC finalizes the
    # widget, and a Ruby handler running inside the GC aborts the process ("object allocation
    # during garbage collection phase"). A dialog's `closed` is safe.
    #
    # Main-loop-confined, with exceptions.
    class Connection
      # @param backend [Object] one of {Protocol}'s backends
      def initialize(backend)
        @backend = backend
        @listeners = []
      end

      # @param method [Symbol] one of the backend's
      # @param args [Array<Object>]
      # @return [Object] its result, round-tripped
      def call(method, *args) = Protocol.round_trip(@backend.public_send(method, *Protocol.round_trip(args)))

      # {#call} for a method that returns nothing: whatever the backend returns stays behind.
      #
      # @param method [Symbol] one of the backend's
      # @param args [Array<Object>]
      # @return [void]
      def command(method, *args)
        @backend.public_send(method, *Protocol.round_trip(args))
        nil
      end

      # Subscribes until {#unsubscribe}; a component that lives as long as the app never does.
      #
      # @yieldparam event [Data] a {Protocol} event, on the GTK main loop
      # @yieldreturn [void]
      # @return [Proc] what {#unsubscribe} takes
      def subscribe(&listener)
        @listeners << listener
        listener
      end

      # @param listener [Proc] what {#subscribe} returned
      # @return [void]
      def unsubscribe(listener)
        @listeners.delete(listener)
      end

      # Hands an event to the subscribers on the GTK main loop; safe from any thread, so a backend's
      # threads call it directly and never learn GLib exists.
      #
      # @param event [Data] a {Protocol} event
      # @return [void]
      def deliver(event)
        copy = Protocol.round_trip(event)
        GLib::Idle.add do
          @listeners.dup.each { |listener| listener.call(copy) }
          false
        end
      end
    end
  end
end
