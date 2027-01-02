# frozen_string_literal: true

module Puri
  module Desktop
    # The models the menu offers, the first the default:
    #
    #   Models                                                                         [+]
    #   unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS                                           [🗑]
    #   The default · thinks before it answers · http://127.0.0.1:8080
    #   Ornith-1.5                                                                 [⤒] [🗑]
    #   http://box:8080
    class ModelsGroup < ConnectionsGroup
      # @param client [Puri::Desktop::SetupClient]
      def initialize(client)
        super('Models', "What Puri's menu offers. The first is the default, and writes each conversation's title.",
              add: 'Add a model')
        @client = client
      end

      private

      # @return [Array<Adw::ActionRow>]
      def build_rows
        add_button.sensitive = !settings.servers.empty?
        settings.models.each_with_index.map do |model, at|
          buttons = [icon_button('user-trash-symbolic', 'Delete') { change(settings.without_model(at)) }]
          unless at.zero?
            buttons.unshift(icon_button('go-top-symbolic', 'Make it the default') do
              change(settings.with_default_model(at))
            end)
          end
          row(model.model, subtitle(model, at), at, *buttons)
        end
      end

      # @param model [Puri::Protocol::ModelSettings]
      # @param at [Integer]
      # @return [String]
      def subtitle(model, at)
        [('The default' if at.zero?), ('thinks before it answers' if model.thinking),
         settings.server(model.server)&.url || 'its server is gone'].compact.join(' · ').then { _1[0].upcase + _1[1..] }
      end

      # @param at [Integer, nil] which model
      # @return [void]
      def edit(at)
        ModelDialog.new(@client, settings.servers, at && settings.models[at]) do |edited|
          change(settings.with_model(edited, at:))
        end.present(self)
      end
    end
  end
end
