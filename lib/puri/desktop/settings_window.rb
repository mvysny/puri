# frozen_string_literal: true

module Puri
  module Desktop
    # Puri's settings, the whole config file as rows: the model servers and the models, then a group
    # per feature, each saying what it sends out of the computer, with its {Protocol::Check}s.
    #
    #   window = SettingsWindow.new(app, setup_client, client)
    #   window.present
    #
    # Nothing is saved until "Apply and restart", which has Core check it all, shows what's wrong in
    # a dialog, or saves the file and activates the app's `restart`. While an answer runs the button
    # says that it would be cut off. Closing with changes asks first. A file with a mistake can be applied
    # unchanged, as reading it may have mended it: the rows show a default where it lacks a value.
    class SettingsWindow < Adw::ApplicationWindow
      # Whisper's sizes that are worth offering.
      #
      # @return [Hash{String => String}]
      WHISPERS = { 'base' => 'Base, 148 MB: faster, more mistakes', 'small' => 'Small, 488 MB',
                   'medium' => 'Medium, 1.5 GB: slower, fewer mistakes' }
                 .transform_keys { "ggerganov/whisper.cpp:ggml-#{_1}.bin" }.freeze

      # @return [Puri::Protocol::Settings, nil] as shown, saved or not; nil when the file can't be read
      attr_reader :settings

      # @return [Gtk::Button]
      attr_reader :apply_button

      # @return [Puri::Desktop::ServersGroup]
      attr_reader :servers

      # @return [Puri::Desktop::ModelsGroup]
      attr_reader :models

      # @return [Array<Puri::Desktop::SettingsGroup>] the features'
      attr_reader :features

      # @param app [Adw::Application] with a `restart` action
      # @param setup [Puri::Desktop::SetupClient]
      # @param client [Puri::Desktop::BackendClient, nil] whose running answers a restart cuts off;
      #   nil when Core isn't there
      def initialize(app, setup, client = nil)
        super(app)
        @setup = setup
        @client = client
        @broken = false
        self.title = 'Settings'
        self.hide_on_close = true
        set_default_size(680, 760)
        @servers = ServersGroup.new(setup)
        @models = ModelsGroup.new(setup)
        @features = [mail, documents, places, dictation, search]
        self.content = layout
        [@servers, @models, *@features].each { |group| group.on_changed { |settings| show_settings(settings) } }
        setup.subscribe { |event| show_checks(event.checks) if event.is_a?(Protocol::ChecksChanged) }
        client&.subscribe { |event| name_button if event.is_a?(Protocol::ConversationsChanged) }
        signal_connect('notify::is-active') { back if active? }
        signal_connect('close-request') { changed? && confirm_close }
      end

      # Shows the file as it is now, unless changes to it wait here.
      #
      # @return [void]
      def present
        back
        super
      end

      # @return [Boolean] whether something isn't saved yet
      def changed? = @settings != @saved

      # @return [void]
      def apply
        mistakes = @setup.save_settings(@settings)
        return application.activate_action('restart', nil) if mistakes.empty?

        dialog = Adw::AlertDialog.new("These settings don't work yet", mistakes.join("\n\n"))
        dialog.add_response('ok', 'OK')
        dialog.present(self)
      end

      private

      # Reads the file again, unless the user is halfway through changing it, and checks again.
      #
      # @return [void]
      def back
        reload unless changed?
        @setup.check
      end

      # @return [void]
      def reload
        @saved = @setup.load_settings
        @toolbar.content = @saved ? @page : @unreadable
        show_settings(@saved)
        [@servers, *@features].each { _1.saved = @saved } if @saved
      end

      # @return [Gtk::Widget]
      def layout
        @apply_button = Gtk::Button.new
        @apply_button.add_css_class('suggested-action')
        @apply_button.signal_connect('clicked') { apply }
        name_button
        header = Adw::HeaderBar.new
        header.pack_start(@apply_button)
        @page = Adw::PreferencesPage.new
        [@servers, @models, *@features].each { @page.add(_1) }
        @unreadable = Adw::StatusPage.new
        @unreadable.icon_name = 'dialog-warning-symbolic'
        @unreadable.title = "Puri can't read its settings"
        @toolbar = Adw::ToolbarView.new
        @toolbar.add_top_bar(header)
        @toolbar.content = @page
        @toolbar
      end

      # @param settings [Puri::Protocol::Settings, nil]
      # @return [void]
      def show_settings(settings)
        @settings = settings
        [@servers, @models, *@features].each { _1.settings = settings } if settings
        enable_apply
      end

      # @return [void]
      def enable_apply
        @apply_button.sensitive = !@settings.nil? && (changed? || @broken)
      end

      # @param checks [Array<Puri::Protocol::Check>]
      # @return [void]
      def show_checks(checks)
        [@servers, *@features].each { _1.checks = checks }
        broken = checks.find { _1.about == 'config' }
        @unreadable.description = Links.markup(broken.text) if broken
        @broken = !broken.nil?
        enable_apply
      end

      # @return [void]
      def name_button
        answering = @client&.list_conversations&.any?(&:running)
        @apply_button.label = answering ? 'Cut off the answer and restart' : 'Apply and restart'
      end

      # @return [Boolean] true, which keeps the window
      def confirm_close
        dialog = Adw::AlertDialog.new('Discard the changes?', "They aren't saved until Puri restarts with them.")
        dialog.add_response('keep', 'Keep editing')
        dialog.add_response('discard', 'Discard')
        dialog.set_response_appearance('discard', :destructive)
        dialog.close_response = 'keep'
        dialog.signal_connect('response') do |_, response|
          if response == 'discard'
            show_settings(@saved)
            close
          end
        end
        dialog.present(self)
        true
      end

      # @return [Puri::Desktop::SettingsGroup]
      def mail
        group = SettingsGroup.new(@setup, 'Mail, contacts and calendar',
                                  'Read from Thunderbird on this computer, which sends nothing. A draft opens in ' \
                                  'Thunderbird, and only you send it.', about: 'mail')
        group.switch(:mail, 'Read Thunderbird')
        group.entry(:mail_profile, 'Profile folder; empty, Puri finds it', folder: true, shown: :mail.to_proc)
        group
      end

      # @return [Puri::Desktop::SettingsGroup]
      def documents
        group = SettingsGroup.new(@setup, 'Documents and notes',
                                  "Found through GNOME's file index and read on this computer, which sends " \
                                  "nothing. Puri writes only in the folder's Notes.", about: 'documents')
        group.switch(:documents, 'Read your documents, and keep notes')
        group.entry(:documents_folder, 'Folder; empty, your Documents', folder: true, shown: :documents.to_proc)
        group
      end

      # @return [Puri::Desktop::SettingsGroup]
      def places
        group = SettingsGroup.new(@setup, 'Places, routes and weather',
                                  "The places you ask about go to OpenStreetMap's public services, and the " \
                                  "weather's, rounded to about a kilometre, to Open-Meteo. Neither needs an account.")
        group.switch(:places, 'Find places and routes')
        group.entry(:tiles, "Map tile server; empty, OpenStreetMap's", shown: :places.to_proc)
        group.switch(:weather, 'Tell the weather', shown: :places.to_proc)
        group.entry(:weather_url, 'Open-Meteo server; empty, the public one',
                    shown: ->(settings) { settings.places && settings.weather })
        group
      end

      # @return [Puri::Desktop::SettingsGroup]
      def dictation
        group = SettingsGroup.new(@setup, 'Dictation',
                                  'Press F5 and speak. Whisper turns it into text on this computer, unless you name ' \
                                  'a server of your own, which your voice then goes to.', about: 'dictation')
        on = :dictation.to_proc
        server = ->(settings) { settings.dictation && settings.dictation_url }
        group.switch(:dictation, 'A mic in the search bar')
        group.choice(:dictation_model, 'Whisper model', WHISPERS,
                     shown: ->(settings) { settings.dictation && !settings.dictation_url })
        group.entry(:dictation_language, "Language, such as en or de; empty, it's detected, more slowly", shown: on)
        group.entry(:dictation_url, "Transcription server; empty, it's this computer", shown: on)
        group.entry(:dictation_key, 'Its key, when it asks for one', secret: true, shown: server)
        group.entry(:dictation_server_model, "Its model's name; empty, whisper-1", shown: server)
        group
      end

      # @return [Puri::Desktop::SettingsGroup]
      def search
        group = SettingsGroup.new(@setup, 'Web search',
                                  "Off without a key of yours, Brave Search's or Exa's. Each query goes to that " \
                                  "engine and may quote your mail; Exa's terms let it train on what you search for.")
        group.entry(:brave_key, 'Brave Search key', secret: true)
        group.entry(:exa_key, 'Exa key', secret: true)
        group
      end
    end
  end
end
