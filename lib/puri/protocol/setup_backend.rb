# frozen_string_literal: true

module Puri
  module Protocol
    # The methods Desktop calls for the settings and the checks. Apart from {Backend}, as it answers
    # when a mistake in the config keeps Core from starting. Includers override every method; the
    # bodies here only raise. Calls come from the GTK main loop and return at once: what takes a
    # server or a download reports through {ChecksChanged} and {ServerTested}.
    #
    #   backend.check                       # ChecksChanged, several times
    #   backend.fix('dictation')            # downloads the model, ChecksChanged as it goes
    #   settings = backend.load_settings
    #   backend.save_settings(settings.with(weather: false))   # => []; Puri reads it when it restarts
    module SetupBackend
      # @return [Puri::Protocol::Settings, nil] the config file's; nil when it can't be read as one
      def load_settings
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Writes the config file, unless something in it is wrong. The running Puri keeps its old one.
      #
      # @param settings [Puri::Protocol::Settings]
      # @return [Array<String>] every mistake, in the settings window's words, the file then
      #   untouched; empty once written
      def save_settings(settings)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Asks a server, saved or not, for its models; a {ServerTested} follows.
      #
      # @param server [Puri::Protocol::ServerSettings]
      # @return [void]
      def test_server(server)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Checks, by the config file, what Puri needs; {ChecksChanged} follow. While a run is under
      # way, another follows it.
      #
      # @return [void]
      def check
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Does a check's {Check#action}; {ChecksChanged} follow. Nothing for one without, or being
      # fixed already.
      #
      # @param check [String] a {Check#id}
      # @return [void]
      def fix(check)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Stops a {#fix}; a download carries on from there the next time.
      #
      # @param check [String] a {Check#id}
      # @return [void]
      def cancel_fix(check)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end
    end
  end
end
