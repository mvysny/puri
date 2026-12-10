# frozen_string_literal: true

module Puri
  module Desktop
    # A {Protocol::Thinking}: its label, dimmed, opening onto its paragraphs.
    #
    #   row = ThinkingRow.new(block, expanded: true) { |block, expanded| … }   # the user toggled it
    #   row.block = block                                                       # the next delta
    #
    # A label per paragraph, each set only when its text changed, so a streamed delta lays out
    # only the paragraph that grew (`D_whole_reply`).
    class ThinkingRow < Gtk::Expander
      # @param block [Puri::Protocol::Thinking]
      # @param expanded [Boolean]
      # @yieldparam block [Puri::Protocol::Thinking] as it was when toggled
      # @yieldparam expanded [Boolean]
      # @yieldreturn [void]
      def initialize(block, expanded: false, &on_toggle)
        super()
        add_css_class('puri-thinking')
        add_css_class('dim-label')
        @paragraphs = Gtk::Box.new(:vertical, 8)
        @paragraphs.margin_top = 6
        @paragraphs.margin_start = 18
        self.child = @paragraphs
        self.expanded = expanded
        @labels = []
        self.block = block
        signal_connect('notify::expanded') { on_toggle&.call(@block, expanded?) }
      end

      # @param block [Puri::Protocol::Thinking]
      # @return [void]
      def block=(block)
        self.label = block.label unless block.label == @block&.label
        block.paragraphs.each_with_index do |text, i|
          label = @labels[i] ||= paragraph
          label.text = text unless label.text == text
        end
        @paragraphs.remove(@labels.pop) while @labels.size > block.paragraphs.size
        @block = block
      end

      private

      # @return [Gtk::Label] appended
      def paragraph
        label = Gtk::Label.new
        label.xalign = 0
        label.wrap = true
        label.wrap_mode = :word_char
        label.selectable = true
        @paragraphs.append(label)
        label
      end
    end
  end
end
