# frozen_string_literal: true

module Puri
  module Desktop
    # The popup's one line about the {Protocol::Check}s, shown while something needs the user:
    #
    #   ⚠  2 things need you                                             [Show] [×]
    #
    #   notice = SetupNotice.new(client)
    #   notice.refresh     # as the popup shows; checks anew only the first time or while it's needed
    #
    # Its × hides it until Puri restarts: a calendar without its copy may be how the user wants it.
    class SetupNotice < Gtk::Box
      # @param todos [Integer] at least one
      # @return [String]
      def self.summary(todos) = todos == 1 ? 'One thing needs you' : "#{todos} things need you"

      # @return [Gtk::Button] opens the {SetupWindow}
      attr_reader :show_button

      # @return [Gtk::Button]
      attr_reader :dismiss_button

      # @param client [Puri::Desktop::SetupClient]
      def initialize(client)
        super(:horizontal, 8)
        @client = client
        @stale = true
        add_css_class('puri-setup-notice')
        mark = Gtk::Image.new(icon_name: 'dialog-warning-symbolic')
        mark.add_css_class('warning')
        @text = Gtk::Label.new
        @text.xalign = 0
        @text.hexpand = true
        @show_button = Gtk::Button.new(label: 'Show')
        @show_button.action_name = 'app.setup'
        @dismiss_button = Gtk::Button.new(icon_name: 'window-close-symbolic')
        @dismiss_button.tooltip_text = 'Hide until Puri restarts'
        @dismiss_button.signal_connect('clicked') do
          @dismissed = true
          self.visible = false
        end
        [@show_button, @dismiss_button].each { _1.add_css_class('flat') }
        [mark, @text, @show_button, @dismiss_button].each { append(_1) }
        self.visible = false
        client.subscribe { |event| update(event) if event.is_a?(Protocol::ChecksChanged) }
      end

      # @return [void]
      def refresh
        @client.check if @stale && !@dismissed
      end

      # @return [String]
      def text = @text.text

      private

      # @param event [Puri::Protocol::ChecksChanged]
      # @return [void]
      def update(event)
        return if event.running

        todos = event.checks.count(&:todo?)
        @stale = todos.positive?
        @text.text = SetupNotice.summary(todos) if @stale
        self.visible = @stale && !@dismissed
      end
    end
  end
end
