# frozen_string_literal: true

module Puri
  module Desktop
    # A dialog over the {SettingsWindow} that edits one thing: Cancel and a save button in its header,
    # over groups of rows. It saves nothing itself; {ServerDialog} and {ModelDialog} hand back what
    # was edited.
    class EditDialog < Adw::Dialog
      # @return [Gtk::Button]
      attr_reader :save_button

      # @param title [String]
      # @param save [String] the save button's label
      # @param groups [Array<Adw::PreferencesGroup>]
      def initialize(title, save, groups)
        super()
        self.title = title
        self.content_width = 480
        page = Adw::PreferencesPage.new
        groups.each { page.add(_1) }
        cancel = Gtk::Button.new(label: 'Cancel')
        cancel.signal_connect('clicked') { close }
        @save_button = Gtk::Button.new(label: save)
        @save_button.add_css_class('suggested-action')
        @save_button.signal_connect('clicked') do
          save_edit
          close
        end
        header = Adw::HeaderBar.new
        header.show_start_title_buttons = header.show_end_title_buttons = false
        header.pack_start(cancel)
        header.pack_end(@save_button)
        toolbar = Adw::ToolbarView.new
        toolbar.add_top_bar(header)
        toolbar.content = page
        self.child = toolbar
      end

      private

      # Hands back what was edited.
      #
      # @return [void]
      def save_edit = raise(NotImplementedError)

      # Hears a client until the dialog closes.
      #
      # @param client [Puri::Desktop::SetupClient]
      # @yieldparam event [Puri::Protocol::ServerTested]
      # @yieldreturn [void]
      # @return [void]
      def on_tested(client)
        listener = client.subscribe { |event| yield event if event.is_a?(Protocol::ServerTested) }
        signal_connect('closed') { client.unsubscribe(listener) }
      end
    end
  end
end
