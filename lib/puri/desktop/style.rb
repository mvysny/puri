# frozen_string_literal: true

module Puri
  module Desktop
    # Puri's CSS on top of Adwaita's, installed once for the display.
    module Style
      # @return [String]
      CSS = <<~CSS
        /* Its shadow is only room for the card's to draw in. */
        window.puri-popup.pill { background: none; outline: none; box-shadow: 0 0 0 20px transparent; }
        window.puri-popup.pill .puri-card {
          background: @window_bg_color; border-radius: 30px; outline: 1px solid alpha(white, 0.07); outline-offset: -1px;
          box-shadow: 0 3px 9px 1px alpha(black, 0.35), 0 0 0 1px alpha(black, 0.05);
        }
        .puri-prompt { font-size: 1.2em; min-height: 46px; padding: 0 16px; border-radius: 23px; }
        window.puri-popup.pill .puri-prompt {
          font-size: 1.35em; min-height: 52px; background: none; box-shadow: none; outline: none;
        }
        .puri-transcript { padding: 6px 18px 18px 18px; }
        .puri-user {
          background: alpha(currentColor, 0.08); border-radius: 18px; padding: 8px 14px;
        }
        .puri-queued .puri-user { opacity: 0.55; }
        .puri-queued-caption { font-size: 0.8em; opacity: 0.55; margin-right: 6px; }
        .puri-reply { line-height: 1.35; }
        .puri-code {
          font-family: monospace; font-size: 0.92em; padding: 10px 12px; border-radius: 10px;
          background: alpha(currentColor, 0.06);
        }
        .puri-table { border-radius: 10px; border: 1px solid alpha(currentColor, 0.12); }
        .puri-table label { padding: 5px 12px; }
        .puri-table label.header { font-weight: bold; background: alpha(currentColor, 0.05); }
        .puri-tool { font-size: 0.9em; }
        .puri-thinking { font-size: 0.9em; }
        .puri-map { border-radius: 12px; }
        .puri-map-note { font-size: 0.85em; opacity: 0.7; }
        button.puri-pin {
          min-width: 16px; min-height: 22px; padding: 1px 6px; border-radius: 12px; font-weight: bold;
          background: @accent_bg_color; color: @accent_fg_color; box-shadow: 0 1px 3px alpha(black, 0.45);
        }
        button.puri-pin-dot {
          min-width: 10px; min-height: 10px; padding: 0; border-radius: 8px;
          background: @accent_bg_color; border: 2px solid white; box-shadow: 0 1px 3px alpha(black, 0.45);
        }
        .puri-handoff button { padding: 6px 14px; }
        .puri-notice { font-style: italic; }
        .puri-confirmation { padding: 14px; }
        .puri-confirmation button { padding: 4px 18px; }
        .puri-status { font-size: 0.9em; }
        .puri-dictation { padding: 8px 16px 4px 16px; }
        entry.puri-listening image.right { color: @error_color; }
        .puri-setup-notice { padding: 0 12px 6px 22px; font-size: 0.9em; }
        .puri-status-bar { font-size: 0.85em; }
        .puri-status-bar dropdown > button { padding: 2px 8px; min-height: 0; }
        .puri-history-row { padding: 6px 4px; }
        .puri-running { color: @accent_color; }
      CSS

      # Safe to call twice.
      #
      # @return [void]
      def self.install
        return if @installed

        provider = Gtk::CssProvider.new
        provider.load(data: CSS)
        Gtk::StyleContext.add_provider_for_display(Gdk::Display.default, provider,
                                                   Gtk::StyleProvider::PRIORITY_APPLICATION)
        @installed = true
      end
    end
  end
end
