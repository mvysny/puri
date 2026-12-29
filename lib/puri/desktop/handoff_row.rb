# frozen_string_literal: true

module Puri
  module Desktop
    # A {Protocol::Handoff}: a button that opens the draft in the user's own app, and under it why
    # it didn't open, when it didn't.
    #
    #   HandoffRow.new(block, stage: ->(uri) { client.stage_handoff(uri) })
    #
    # A click turns the button off for {PAUSE}, so a double click opens one window, not two. Not
    # until the desktop answers: with no portal running, GTK 4.24 never does. It never takes focus
    # on its own, so a stray Enter in the entry can't press it.
    class HandoffRow < Gtk::Box
      # @return [Integer] milliseconds
      PAUSE = 1000

      # @return [Gtk::Button]
      attr_reader :button

      # @return [Gtk::Label] why the draft didn't open; hidden while there is nothing to say
      attr_reader :problem

      # @param block [Puri::Protocol::Handoff]
      # @param stage [Proc] takes the block's URI, gives the one to open, as
      #   {Protocol::Backend#stage_handoff}
      # @param launcher [#open] {DraftLauncher}; a spec's records instead
      def initialize(block, stage:, launcher: DraftLauncher)
        super(:vertical, 6)
        add_css_class('puri-handoff')
        @stage = stage
        @launcher = launcher
        @icon = Gtk::Image.new
        # Wrapped, never cut: the title names every recipient.
        @title = Gtk::Label.new
        @title.wrap = true
        @title.wrap_mode = :word_char
        @title.xalign = 0
        content = Gtk::Box.new(:horizontal, 10)
        content.append(@icon)
        content.append(@title)
        @button = Gtk::Button.new
        @button.child = content
        @button.halign = :start
        @button.focus_on_click = false
        @button.signal_connect('clicked') { open_draft }
        @problem = Gtk::Label.new
        @problem.wrap = true
        @problem.wrap_mode = :word_char
        @problem.xalign = 0
        @problem.add_css_class('error')
        @problem.visible = false
        append(@button)
        append(@problem)
        self.block = block
      end

      # @param block [Puri::Protocol::Handoff]
      # @return [void]
      def block=(block)
        @block = block
        @title.text = block.title
        @icon.icon_name = block.uri.start_with?('mailto:') ? 'mail-message-new-symbolic' : 'x-office-calendar-symbolic'
      end

      # @return [String] what the button says
      def title = @title.text

      private

      # @return [void]
      def open_draft
        pause
        @problem.visible = false
        @launcher.open(@stage.call(@block.uri), root) { |problem| opened(problem) }
      rescue ArgumentError, SystemCallError => e
        opened(e.message)
      end

      # @return [void]
      def pause
        @button.sensitive = false
        GLib::Timeout.add(PAUSE) do
          @button.sensitive = true
          false
        end
      end

      # @param problem [String, nil]
      # @return [void]
      def opened(problem)
        @problem.text = "This draft didn't open: #{problem}" if problem
        @problem.visible = !problem.nil?
      end
    end
  end
end
