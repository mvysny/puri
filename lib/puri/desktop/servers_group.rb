# frozen_string_literal: true

module Puri
  module Desktop
    # The model servers, each by its address over what its {Protocol::Check}s say:
    #
    #   Model servers                                                                  [+]
    #   ✓ http://127.0.0.1:8080                                                        [🗑]
    #     The model, ggml-org/Qwen3.5-4B-GGUF:Q4_K_M, on http://127.0.0.1:8080
    class ServersGroup < ConnectionsGroup
      # @return [Array<String>] the check states, worst first
      WORST = %w[todo busy note done].freeze

      # @param client [Puri::Desktop::SetupClient]
      def initialize(client)
        super('Model servers', 'Everything in a conversation goes to the server that answers it: what you ask, and ' \
                               'what Puri reads for it. https://puri-ai.de/server.html says how to run one on this ' \
                               'computer.', add: 'Add a server')
        @client = client
        @checks = []
      end

      # @param checks [Array<Puri::Protocol::Check>] everyone's
      # @return [void]
      def checks=(checks)
        # A download re-sends them all five times a second, and a rebuilt row loses its click and the focus.
        checks = checks.select { _1.about.start_with?('server:') }
        return if checks == @checks

        @checks = checks
        rebuild if settings
      end

      # @param settings [Puri::Protocol::Settings] the file's, which the checks are about: a server
      #   changed since shows none
      # @return [void]
      def saved=(settings)
        @saved = settings
        rebuild if self.settings
      end

      private

      # @return [Array<Adw::ActionRow>]
      def build_rows
        settings.servers.map do |server|
          checks = @checks.select { _1.about == "server:#{server.id}" && server == @saved&.server(server.id) }
          row = row(server.url.to_s, checks.map(&:text).join("\n"), server,
                    icon_button('user-trash-symbolic', 'Delete') { change(settings.without_server(server.id)) })
          state = WORST.find { |worst| checks.any? { _1.state == worst } }
          row.add_prefix(mark(state)) if state
          row
        end
      end

      # @param state [String]
      # @return [Gtk::Image]
      def mark(state)
        icon, style = CheckLine::MARKS.fetch(state)
        mark = Gtk::Image.new(icon_name: icon)
        mark.add_css_class(style)
        mark
      end

      # @param server [Puri::Protocol::ServerSettings, nil]
      # @return [void]
      def edit(server)
        ServerDialog.new(@client, server) { |edited| change(settings.with_server(edited)) }.present(self)
      end
    end
  end
end
