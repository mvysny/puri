# frozen_string_literal: true

module Puri
  module Desktop
    # The popup's one line about a newer Puri, shown once one is out:
    #
    #   ⭳  Puri 0.2 is out                                      [Open its page] [×]
    #
    # Its × hides it until Puri restarts, or a still newer one is out. Puri installs nothing itself
    # (`D_release_check`).
    class ReleaseNotice < Gtk::Box
      # @return [String]
      HOW = 'In your browser: download puri.flatpak there, quit Puri with Ctrl+Q, and open the file to install it'

      # @return [Gtk::LinkButton] opens the release's page
      attr_reader :page_button

      # @return [Gtk::Button]
      attr_reader :dismiss_button

      # @param client [Puri::Desktop::SetupClient]
      def initialize(client)
        super(:horizontal, 8)
        add_css_class('puri-setup-notice')
        mark = Gtk::Image.new(icon_name: 'software-update-available-symbolic')
        @text = Gtk::Label.new
        @text.xalign = 0
        @text.hexpand = true
        @page_button = Gtk::LinkButton.new('', 'Open its page')
        @page_button.tooltip_text = HOW
        @dismiss_button = Gtk::Button.new(icon_name: 'window-close-symbolic')
        @dismiss_button.tooltip_text = 'Hide until Puri restarts'
        @dismiss_button.add_css_class('flat')
        @dismiss_button.signal_connect('clicked') do
          @dismissed = @release
          self.visible = false
        end
        [mark, @text, @page_button, @dismiss_button].each { append(_1) }
        show_release(client.newer_release)
        client.subscribe { |event| show_release(event.release) if event.is_a?(Protocol::ReleaseChanged) }
      end

      # @return [String]
      def text = @text.text

      private

      # @param release [Puri::Protocol::Release, nil]
      # @return [void]
      def show_release(release)
        @release = release
        if release
          @text.text = "Puri #{release.version} is out"
          @page_button.uri = release.page
        end
        self.visible = !release.nil? && release != @dismissed
      end
    end
  end
end
