# frozen_string_literal: true

module Puri
  module Desktop
    # One {Protocol::Check}: a mark for its state, its text, and a button for its action:
    #
    #   ⚠  GNOME's file index leaves out ~/Documents, …   [Add it to the index's Search Locations]
    #
    #   line = CheckLine.new(check, client)
    #   line.check = event.checks.first   # in place, so the button stays under the pointer
    class CheckLine < Gtk::Box
      # Each state's icon and the style class that colours it.
      #
      # @return [Hash{String => Array(String, String)}]
      MARKS = { 'done' => %w[object-select-symbolic success], 'note' => %w[dialog-information-symbolic dim-label],
                'todo' => %w[dialog-warning-symbolic warning],
                'busy' => %w[content-loading-symbolic accent] }.freeze

      # @return [Puri::Protocol::Check]
      attr_reader :check

      # @return [Gtk::Button] hidden for a check with no action
      attr_reader :button

      # @param check [Puri::Protocol::Check]
      # @param client [Puri::Desktop::SetupClient]
      def initialize(check, client)
        super(:horizontal, 12)
        @mark = Gtk::Image.new
        @mark.valign = :start
        @mark.margin_top = 2
        @text = Gtk::Label.new
        @text.xalign = 0
        @text.wrap = true
        @text.wrap_mode = :word_char
        @text.natural_wrap_mode = :none
        @button = Gtk::Button.new
        @button.halign = :start
        @button.signal_connect('clicked') { client.fix(@check.id) }
        column = Gtk::Box.new(:vertical, 6)
        column.hexpand = true
        [@text, @button].each { column.append(_1) }
        append(@mark)
        append(column)
        self.check = check
      end

      # @param check [Puri::Protocol::Check]
      # @return [void]
      def check=(check)
        icon, style = MARKS.fetch(check.state)
        @mark.icon_name = icon
        @mark.css_classes = [style]
        @text.markup = Links.markup(check.text.strip)
        # A command to copy, or a link; and not focusable, or a window opens with it selected.
        @text.selectable = !check.busy?
        @text.focusable = false
        @button.label = check.action.to_s
        @button.visible = !check.action.nil?
        @check = check
      end
    end
  end
end
