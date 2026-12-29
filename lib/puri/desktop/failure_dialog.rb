# frozen_string_literal: true

module Puri
  module Desktop
    # What the shortcut shows in place of the popup when Puri can't start: the error, and the way to
    # fix it: the settings, or the config file when the settings can't read it either.
    #
    #   FailureDialog.new(app, "There's no folder /home/me/Papers for the documents.", settings: true,
    #                     config: '/home/me/.config/puri/config.json').present
    #
    # It is the app's only window, and closing it ends Puri, so the next press of the shortcut
    # starts a fresh one, which reads the config again: fix the file, press the shortcut. The
    # settings window, when picked, takes its place.
    class FailureDialog < Adw::AlertDialog
      # @param app [Adw::Application]
      # @param message [String] what went wrong, as Core words it
      # @param config [String, nil] the file to fix, which a button opens; nil offers none
      # @param settings [Boolean] whether to offer the app's `settings` action
      def initialize(app, message, config: nil, settings: false)
        super("Puri can't start", nil)
        @app = app
        @config = config
        self.extra_child = message_label(message)
        self.prefer_wide_layout = true
        add_response('quit', 'Quit')
        self.close_response = 'quit'
        self.default_response = 'quit'
        offer('open', 'Open config.json') if config
        offer('settings', 'Settings') if settings
        signal_connect('response') do |_, response|
          open_config if response == 'open'
          @app.activate_action('settings', nil) if response == 'settings'
        end
      end

      # Shows it in a window of its own, the app's: no popup is there to hold it.
      #
      # @return [void]
      def present
        super(nil)
        @app.add_window(root)
      end

      private

      # Adds a response, the default until another is added.
      #
      # @param response [String]
      # @param label [String]
      # @return [void]
      def offer(response, label)
        set_response_appearance(default_response, :default)
        add_response(response, label)
        set_response_appearance(response, :suggested)
        self.default_response = response
      end

      # Unfocusable, or it opens with all its text selected; selectable, for a search or a bug
      # report.
      #
      # @param message [String]
      # @return [Gtk::Label]
      def message_label(message)
        label = Gtk::Label.new(message)
        label.wrap = true
        label.wrap_mode = :word_char
        label.selectable = true
        label.focusable = false
        label
      end

      # In the user's editor. Puri is held until the launch is through: the dialog closes on the
      # click, and with it would go Puri, the launch half done.
      #
      # @return [void]
      def open_config
        @app.hold
        Gio::AppInfo.launch_default_for_uri_async(Gio::File.new_for_path(@config).uri, nil, nil) do |_, result|
          Gio::AppInfo.launch_default_for_uri_finish(result)
        rescue GLib::ErrorInfo => e # not GLib::Error, which Gio::IOError isn't
          warn "puri: can't open #{@config}: #{e.message}"
        ensure
          @app.release
        end
      end
    end
  end
end
