# frozen_string_literal: true

module Puri
  module Desktop
    # Adds or edits a model server, and tests it:
    #
    #   ServerDialog.new(client, nil) { |server| add(server) }.present(window)
    #
    # A failed test doesn't stop the user from saving: the server may just be off.
    class ServerDialog < EditDialog
      # @return [Adw::EntryRow]
      attr_reader :address

      # @return [Adw::PasswordEntryRow]
      attr_reader :key

      # @return [Adw::ButtonRow]
      attr_reader :test_button

      # @return [Gtk::Label] what the test found
      attr_reader :result

      # @param client [Puri::Desktop::SetupClient]
      # @param server [Puri::Protocol::ServerSettings, nil] nil adds one
      # @yieldparam server [Puri::Protocol::ServerSettings] as edited, its id kept
      # @yieldreturn [void]
      def initialize(client, server, &on_saved)
        @server = server || Protocol::ServerSettings.new(url: nil)
        @on_saved = on_saved
        @address = Adw::EntryRow.new
        @address.title = 'Address, such as http://127.0.0.1:8080'
        @address.text = @server.url.to_s
        @key = Adw::PasswordEntryRow.new
        @key.title = 'Key, when it asks for one'
        @key.text = @server.api_key.to_s
        @test_button = Adw::ButtonRow.new
        @test_button.title = 'Test'
        @result = Gtk::Label.new
        @result.wrap = true
        @result.wrap_mode = :word_char
        @result.xalign = 0
        @result.margin_top = 12
        super(server ? 'Edit server' : 'Add a server', server ? 'Done' : 'Add', [group])

        [@address, @key].each { |row| row.signal_connect('changed') { edited } }
        @test_button.signal_connect('activated') { test(client) }
        on_tested(client) { |event| show_result(event) if event.server == @tested }
        edited
        set_focus(@address)
      end

      private

      # @return [Adw::PreferencesGroup]
      def group
        group = Adw::PreferencesGroup.new
        [@address, @key, @test_button, @result].each { group.add(_1) }
        group
      end

      # @return [Puri::Protocol::ServerSettings]
      def server
        @server.with(url: @address.text.strip, api_key: @key.text.strip.then { _1 unless _1.empty? })
      end

      # @return [void]
      def edited
        filled = !@address.text.strip.empty?
        save_button.sensitive = filled
        @test_button.sensitive = filled
        @tested = nil
        @result.text = ''
      end

      # @param client [Puri::Desktop::SetupClient]
      # @return [void]
      def test(client)
        @tested = server
        @result.css_classes = ['dim-label']
        @result.text = 'Asking it for its models…'
        client.test_server(@tested)
      end

      # @param event [Puri::Protocol::ServerTested]
      # @return [void]
      def show_result(event)
        @result.css_classes = [event.mistake ? 'warning' : 'success']
        @result.text = if event.mistake then "It has no answer for Puri: #{event.mistake}."
                       elsif event.models.empty? then 'It answers, but has no models.'
                       else "It answers, and has #{event.models.first(5).join(', ')}#{more(event.models.size - 5)}."
                       end
      end

      # @param count [Integer]
      # @return [String]
      def more(count) = count.positive? ? " and #{count} more" : ''

      # @return [void]
      def save_edit = @on_saved.call(server)
    end
  end
end
