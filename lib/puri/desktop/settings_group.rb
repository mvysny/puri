# frozen_string_literal: true

module Puri
  module Desktop
    # One feature's rows in the {SettingsWindow}, each on a member of {Protocol::Settings}, with the
    # feature's checks under them:
    #
    #   group = SettingsGroup.new(client, 'Mail', 'Read on this computer; nothing leaves.', about: 'mail')
    #   group.switch(:mail, 'Read Thunderbird')
    #   group.entry(:mail_profile, 'Profile folder', shown: :mail.to_proc)
    #   group.on_changed { |settings| group.settings = settings }   # whoever holds the settings
    #   group.saved = group.settings = settings
    #   group.checks = event.checks     # it picks its own
    class SettingsGroup < Adw::PreferencesGroup
      # @param client [Puri::Desktop::SetupClient]
      # @param title [String]
      # @param description [String] what the feature sends out of the computer
      # @param about [String, nil] the {Protocol::Check#about} of its checks
      def initialize(client, title, description, about: nil)
        super()
        self.title = Protocol::Markup.escape(title)
        self.description = Links.markup(description)
        @about = about
        @checks_row = ChecksRow.new(client)
        @checks = []
        @rows = {}
        @refresh = []
      end

      # @param member [Symbol]
      # @return [Gtk::Widget, nil] its row, when it's one of this group's
      def row(member) = @rows[member]

      # @yieldparam settings [Puri::Protocol::Settings] with what the user changed
      # @yieldreturn [void]
      # @return [void]
      def on_changed(&listener)
        @on_changed = listener
      end

      # @param member [Symbol] a Boolean one
      # @param title [String]
      # @param shown [Proc] given the settings, whether the row shows
      # @return [void]
      def switch(member, title, shown: ->(_) { true })
        row = Adw::SwitchRow.new
        row.title = title
        row.signal_connect('notify::active') { changed(member, row.active?) }
        place(member, row, shown) { |on| row.active = on }
      end

      # @param member [Symbol] a String one, nil when the field is empty
      # @param title [String]
      # @param secret [Boolean]
      # @param folder [Boolean] whether a button picks a folder
      # @param shown [Proc] see {#switch}
      # @return [void]
      def entry(member, title, secret: false, folder: false, shown: ->(_) { true })
        row = secret ? Adw::PasswordEntryRow.new : Adw::EntryRow.new
        row.title = title
        row.signal_connect('changed') { changed(member, row.text.empty? ? nil : row.text) }
        row.add_suffix(folder_button(row)) if folder
        # Only when it differs, or the cursor jumps while the user types.
        place(member, row, shown) { |text| row.text = text.to_s if row.text != text.to_s }
      end

      # @param member [Symbol] a String one
      # @param title [String]
      # @param choices [Hash{String => String}] what to show for each value; another value, written
      #   into the file by hand, is offered as it is
      # @param shown [Proc] see {#switch}
      # @return [void]
      def choice(member, title, choices, shown: ->(_) { true })
        row = Adw::ComboRow.new
        row.title = title
        values = nil
        row.signal_connect('notify::selected') { changed(member, values[row.selected]) }
        place(member, row, shown) do |value|
          unless values&.include?(value)
            values = [*choices.keys, value].compact.uniq
            row.model = Gtk::StringList.new(values.map { choices.fetch(_1, _1) })
          end
          row.selected = values.index(value) || Gtk::INVALID_LIST_POSITION
        end
      end

      # @param settings [Puri::Protocol::Settings]
      # @return [void]
      def settings=(settings)
        @loading = true
        @settings = settings
        @refresh.each { _1.call(settings) }
        show_checks
      ensure
        @loading = false
      end

      # @param settings [Puri::Protocol::Settings] the file's, which the checks are about: they hide
      #   while a row here differs from it
      # @return [void]
      def saved=(settings)
        @saved = settings
        show_checks
      end

      # @param checks [Array<Puri::Protocol::Check>] everyone's
      # @return [void]
      def checks=(checks)
        @checks = checks.select { _1.about == @about }
        show_checks
      end

      private

      # @return [void]
      def show_checks
        # Here rather than in the constructor, or the rows would come after it.
        add(@checks_row) unless @checks_row.parent
        same = @settings && @saved && @rows.keys.all? { @settings.public_send(_1) == @saved.public_send(_1) }
        @checks_row.checks = same ? @checks : []
      end

      # @param member [Symbol]
      # @param row [Gtk::Widget]
      # @param shown [Proc]
      # @yieldparam value [Object] the member's, to put in the row
      # @yieldreturn [void]
      # @return [void]
      def place(member, row, shown)
        @rows[member] = row
        add(row)
        @refresh << lambda do |settings|
          yield settings.public_send(member)
          row.visible = shown.call(settings) ? true : false
        end
      end

      # @param member [Symbol]
      # @param value [Object]
      # @return [void]
      def changed(member, value)
        @on_changed&.call(@settings.with(member => value)) unless @loading
      end

      # @param row [Adw::EntryRow] which takes the folder picked
      # @return [Gtk::Button]
      def folder_button(row)
        button = Gtk::Button.new(icon_name: 'folder-open-symbolic')
        button.tooltip_text = 'Pick a folder'
        button.valign = :center
        button.add_css_class('flat')
        button.signal_connect('clicked') do
          dialog = Gtk::FileDialog.new
          dialog.select_folder(root, nil) do |_, result|
            row.text = dialog.select_folder_finish(result).path
          rescue Gtk::DialogError::Dismissed
            nil # the user's Cancel
          rescue GLib::ErrorInfo => e # not GLib::Error: a domain's own class, as Gio::IOError, isn't one
            warn "puri: no folder picked: #{e.message}"
          end
        end
        button
      end
    end
  end
end
