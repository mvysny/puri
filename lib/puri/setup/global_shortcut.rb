# frozen_string_literal: true

require 'fileutils'

module Puri
  module Setup
    # The key that opens Puri in a Flatpak, which can't write GNOME's settings as {Install} does, so the
    # desktop's portal binds it, and starts Puri at login, as the key reaches only a running Puri:
    #
    #   shortcut = GlobalShortcut.new
    #   shortcut.start      # binds again what the user agreed to earlier, without asking
    #   shortcut.found      # => Found(state: :none): nothing yet
    #   shortcut.choose     # GNOME's dialog; => Found(state: :bound, keys: "Alt+Super+Space", at_login: true)
    #   shortcut.close
    #
    # The user changes the keys later in GNOME's Settings, on Puri's page under Apps. Thread-safe.
    #
    # == Implementation details
    #
    # The portal can't say what it would bind without asking (`R_portal_shortcut`), so a file in Puri's
    # state folder remembers that the user agreed. Without it a login would bring up the dialog.
    #
    # Each binding is a {Portal} connection with a thread of its own, which then waits for the key:
    # the portal takes one attempt per session, and drops the key with the connection.
    class GlobalShortcut
      # What became of the shortcut.
      #
      # @!attribute [r] state
      #   @return [Symbol] `:bound`; `:none`, not asked for yet, or the user said no; `:off`, known to
      #     GNOME but without keys, and then it never asks again; `:unavailable`
      # @!attribute [r] keys
      #   @return [String, nil] as a person reads them, when bound
      # @!attribute [r] at_login
      #   @return [Boolean] false when GNOME refused just now to start Puri at login; what the user
      #     switches there later Puri can't see
      # @!attribute [r] reason
      #   @return [String, nil] why it's unavailable
      class Found < Data.define(:state, :keys, :at_login, :reason)
        # @param state [Symbol]
        # @param keys [String, nil]
        # @param at_login [Boolean]
        # @param reason [String, nil]
        def initialize(state:, keys: nil, at_login: true, reason: nil) = super
      end

      # @return [String] the keys it asks for, as the XDG shortcuts specification writes them
      KEYS = 'LOGO+ALT+space'

      # @return [String] the shortcut's id for the portal, which keeps it
      ID = 'open'

      # @return [Integer] seconds {#found} waits for an earlier shortcut to be bound again
      PATIENCE = 5

      # @param address [String, nil] the session bus's; nil for the user's own
      # @param env [#[]] where `XDG_STATE_HOME` comes from
      def initialize(address: nil, env: ENV)
        @address = address
        state = env['XDG_STATE_HOME'].to_s.empty? ? File.join(Dir.home, '.local', 'state') : env['XDG_STATE_HOME']
        @agreed = File.join(state, 'puri', 'shortcut-agreed')
        @lock = Mutex.new
        @changed = ConditionVariable.new
        @found = Found.new(state: :none)
      end

      # Returns at once.
      #
      # @return [void]
      def start
        bind { true } if File.exist?(@agreed)
      end

      # Asks the user, and waits for their answer.
      #
      # @return [Puri::Setup::GlobalShortcut::Found]
      def choose
        bind { |portal| at_login?(portal) }
        @lock.synchronize do
          @changed.wait(@lock) until @found
          @found
        end
      end

      # @return [Puri::Setup::GlobalShortcut::Found] as of now
      def found
        @lock.synchronize do
          @changed.wait(@lock, PATIENCE) unless @found
          @found || Found.new(state: :none)
        end
      end

      # Lets go of the key, until the next {#start}.
      #
      # @return [void]
      def close
        @thread&.kill&.join
      end

      private

      # @yieldparam portal [Puri::Setup::Portal] once the user agreed
      # @yieldreturn [Boolean] {Found#at_login}
      # @return [void]
      def bind(&at_login)
        close
        @lock.synchronize { @found = nil }
        @thread = Thread.new do
          Portal.open(@address) { |portal| hold(portal, &at_login) }
        rescue StandardError => e # or {#choose} would wait forever
          warn "puri: no global shortcut: #{e.message}"
          self.found = Found.new(state: :unavailable, reason: e.message)
        end
      end

      # Binds the key, then waits for it.
      #
      # @param portal [Puri::Setup::Portal]
      # @yieldparam portal [Puri::Setup::Portal] see {#bind}
      # @yieldreturn [Boolean]
      # @return [void]
      def hold(portal)
        portal.on_signal('GlobalShortcuts', 'Activated') { |_, _, _, options| pressed(portal, options) }
        code, results = ask(portal)
        remember(code.zero?)
        return self.found = Found.new(state: :none) unless code.zero?

        at_login = yield portal
        self.found = agreed(results['shortcuts'], at_login)
        portal.on_signal('GlobalShortcuts', 'ShortcutsChanged') { |_, now| self.found = agreed(now, at_login) }
        portal.listen
      end

      # @param shortcuts [Array] the portal's, as {#keys_of} takes them
      # @param at_login [Boolean]
      # @return [Puri::Setup::GlobalShortcut::Found]
      def agreed(shortcuts, at_login)
        keys = keys_of(shortcuts)
        Found.new(state: keys ? :bound : :off, keys:, at_login:)
      end

      # @param portal [Puri::Setup::Portal]
      # @return [Array(Integer, Hash{String => Object})] {Portal#request}'s
      def ask(portal)
        code, results = portal.request('GlobalShortcuts', 'CreateSession', { 'session_handle_token' => %w[s puri] })
        return [code, results] unless code.zero?

        shortcut = [ID, { 'description' => ['s', 'Open Puri'], 'preferred_trigger' => ['s', KEYS] }]
        portal.request('GlobalShortcuts', 'BindShortcuts', results['session_handle'], [shortcut], '', {})
      end

      # Has GNOME start Puri at login, which it does without a dialog. Only as the user agrees to the
      # key: asked at a later start, it would switch on again what they switched off in GNOME's Settings.
      #
      # @param portal [Puri::Setup::Portal]
      # @return [Boolean]
      def at_login?(portal)
        _, results = portal.request('Background', 'RequestBackground', '',
                                    { 'reason' => ['s', 'Its shortcut works only while Puri runs.'],
                                      'autostart' => ['b', true],
                                      'commandline' => ['as', %w[puri --gapplication-service]] })
        results['autostart'] == true
      rescue DBus::Error => e
        warn "puri: can't start at login: #{e.message}"
        false
      end

      # Over the bus, as `gapplication launch` does it, so Puri's window takes the focus by the token.
      #
      # @param portal [Puri::Setup::Portal]
      # @param options [Hash{String => Object}] the signal's
      # @return [void]
      def pressed(portal, options)
        portal.activate(Install::APP_ID, options['activation_token'])
      rescue DBus::Error => e
        warn "puri: the shortcut can't open Puri: #{e.message}"
      end

      # @param shortcuts [Array] the portal's: `[["open", { "trigger_description" => "Press <Alt><Super>space" }]]`
      # @return [String, nil] "Alt+Super+Space"; nil without keys
      def keys_of(shortcuts)
        text = shortcuts.to_h.dig(ID, 'trigger_description').to_s
        accelerator = text[/(<\w+>)*\w+\z/]
        return if text.empty?

        accelerator ? Install.label(accelerator) : text
      end

      # @param agreed [Boolean]
      # @return [void]
      def remember(agreed)
        return FileUtils.rm_f(@agreed) unless agreed

        FileUtils.mkdir_p(File.dirname(@agreed), mode: 0o700)
        FileUtils.touch(@agreed)
      end

      # @param found [Puri::Setup::GlobalShortcut::Found]
      # @return [void]
      def found=(found)
        @lock.synchronize do
          @found = found
          @changed.broadcast
        end
      end
    end
  end
end
