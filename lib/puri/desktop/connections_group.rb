# frozen_string_literal: true

module Puri
  module Desktop
    # A list in the {SettingsWindow}, the {ServersGroup}'s or the {ModelsGroup}'s: a row per item,
    # which a click edits and a button deletes, and a + in the header.
    #
    #   class ServersGroup < ConnectionsGroup   # overrides #rows, and calls #row for each
    class ConnectionsGroup < Adw::PreferencesGroup
      # @return [Gtk::Button]
      attr_reader :add_button

      # @return [Array<Adw::ActionRow>]
      attr_reader :rows

      # @param title [String]
      # @param description [String]
      # @param add [String] the + button's tooltip
      def initialize(title, description, add:)
        super()
        self.title = title
        self.description = Links.markup(description)
        @rows = []
        @add_button = icon_button('list-add-symbolic', add) { edit(nil) }
        self.header_suffix = @add_button
      end

      # @yieldparam settings [Puri::Protocol::Settings] with what the user changed
      # @yieldreturn [void]
      # @return [void]
      def on_changed(&listener)
        @on_changed = listener
      end

      # @param settings [Puri::Protocol::Settings]
      # @return [void]
      def settings=(settings)
        return if settings == @settings

        @settings = settings
        rebuild
      end

      private

      # @return [Puri::Protocol::Settings]
      attr_reader :settings

      # @return [Array<Adw::ActionRow>] a row per item, each from {#row}
      def build_rows = raise(NotImplementedError)

      # Opens the dialog that adds or edits an item.
      #
      # @param item [Object, nil] nil adds one
      # @return [void]
      def edit(item) = raise(NotImplementedError)

      # @return [void]
      def rebuild
        @rows.each { remove(_1) }
        @rows = build_rows
        @rows.each { add(_1) }
      end

      # @param settings [Puri::Protocol::Settings]
      # @return [void]
      def change(settings) = @on_changed&.call(settings)

      # @param title [String]
      # @param subtitle [String]
      # @param item [Object] what {#edit} gets on a click
      # @param buttons [Array<Gtk::Button>]
      # @return [Adw::ActionRow]
      def row(title, subtitle, item, *buttons)
        row = Adw::ActionRow.new
        row.title = Protocol::Markup.escape(title)
        row.subtitle = Links.markup(subtitle)
        row.activatable = true
        row.signal_connect('activated') { edit(item) }
        buttons.each { row.add_suffix(_1) }
        row
      end

      # @param icon [String]
      # @param tooltip [String]
      # @yieldreturn [void]
      # @return [Gtk::Button]
      def icon_button(icon, tooltip, &clicked)
        button = Gtk::Button.new(icon_name: icon)
        button.tooltip_text = tooltip
        button.valign = :center
        button.add_css_class('flat')
        button.signal_connect('clicked') { clicked.call }
        button
      end
    end
  end
end
