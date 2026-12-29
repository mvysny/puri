# frozen_string_literal: true

module Puri
  module Desktop
    # Opens a draft in the user's own mail or calendar app:
    #
    #   DraftLauncher.open('mailto:jana@example.com?subject=Hi', window) { |problem| show(problem) }
    #   DraftLauncher.open('file:///home/u/…/handoff-8a1d….ics', window) { |problem| show(problem) }
    #
    # On GNOME, in a Flatpak or not, GTK asks the desktop's portal. A `mailto:` goes to the default
    # mail app; a file asks the user, "Open With", when several apps take it. The portal closes that
    # dialog once the caller leaves the bus, so no command such as `xdg-open` can do this.
    module DraftLauncher
      # @param uri [String] a `mailto:` or a `file:` URI
      # @param parent [Gtk::Window, nil] what the dialog belongs to
      # @yieldparam problem [String, nil] why it didn't open; nil once the desktop took the draft,
      #   which doesn't say that a window is up, and when the user closed the dialog
      # @yieldreturn [void]
      # @return [void]
      def self.open(uri, parent)
        launcher = uri.start_with?('file:') ? Gtk::FileLauncher.new(Gio::File.new_for_uri(uri)) : Gtk::UriLauncher.new(uri)
        launcher.launch(parent, nil) do |_, result|
          launcher.launch_finish(result)
          yield nil
        rescue Gtk::DialogError::Dismissed
          yield nil
        rescue GLib::ErrorInfo => e # not Gtk::DialogError: GTK passes on the portal's own, as Gio::IOError
          yield e.message
        end
      end
    end
  end
end
