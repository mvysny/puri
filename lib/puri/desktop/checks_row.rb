# frozen_string_literal: true

module Puri
  module Desktop
    # A list row of {CheckLine}s, hidden while there are none:
    #
    #   row = ChecksRow.new(client)
    #   group.add(row)
    #   row.checks = event.checks.select { _1.about == 'mail' }
    class ChecksRow < Adw::PreferencesRow
      # @return [Array<Puri::Desktop::CheckLine>]
      attr_reader :lines

      # @param client [Puri::Desktop::SetupClient]
      def initialize(client)
        super()
        @client = client
        @lines = []
        @box = Gtk::Box.new(:vertical, 14)
        %i[top bottom start end].each { @box.send(:"margin_#{_1}=", 12) }
        self.child = @box
        self.activatable = false
        self.focusable = false
        self.visible = false
      end

      # @param checks [Array<Puri::Protocol::Check>]
      # @return [void]
      def checks=(checks)
        if checks.map(&:id) == @lines.map { _1.check.id }
          @lines.zip(checks) { |line, check| line.check = check }
        else
          @lines.each { @box.remove(_1) }
          @lines = checks.map { CheckLine.new(_1, @client) }
          @lines.each { @box.append(_1) }
        end
        self.visible = !checks.empty?
      end
    end
  end
end
