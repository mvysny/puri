# frozen_string_literal: true

require 'json'

module Puri
  module Desktop
    # Opens a place's openstreetmap.org URL where the user can look around it: in GNOME Maps,
    # which reads the URL and shows the place itself, or in the browser where Maps isn't installed.
    #
    #   MapsLauncher.open('https://www.openstreetmap.org/node/9444805490')
    #
    # Maps is asked over the session bus, which starts it: a Flatpak can't see which apps the
    # desktop has, and the URL's default handler is the browser.
    module MapsLauncher
      # @return [String] Maps' name on the bus
      MAPS = 'org.gnome.Maps'

      # Returns at once. A failure is printed, never raised: a click has no one to tell.
      #
      # @param url [String]
      # @param bus [Gio::DBusConnection, nil] the session's by default
      # @yieldparam url [String] what Maps didn't take; without a block the default browser opens it
      # @yieldreturn [void]
      # @return [void]
      def self.open(url, bus: nil, &browser)
        browser ||= method(:browse)
        bus ||= Gio.bus_get_sync(:session)
        bus.call(MAPS, "/#{MAPS.tr('.', '/')}", 'org.freedesktop.Application', 'Open', arguments(url),
                 nil, :none, -1, nil) do |_, result|
          bus.call_finish(result)
        rescue GLib::ErrorInfo => e
          warn "puri: GNOME Maps can't open #{url}: #{e.message}" unless e.is_a?(Gio::DBusError::ServiceUnknown)
          browser.call(url)
        end
      rescue GLib::ErrorInfo => e
        warn "puri: can't reach GNOME Maps: #{e.message}"
        browser.call(url)
      end

      # @param url [String]
      # @return [GLib::Variant] `Open`'s, with the token that lets a Maps already running come to the front
      def self.arguments(url)
        token = Gdk::Display.default&.app_launch_context&.get_startup_notify_id(nil, [])
        platform = token ? "{'activation-token': <#{JSON.generate(token)}>}" : '{}'
        GLib::Variant.parse("([#{JSON.generate(url)}], @a{sv} #{platform})", nil)
      end
      private_class_method :arguments

      # @param url [String]
      # @return [void]
      def self.browse(url)
        Gio::AppInfo.launch_default_for_uri_async(url, nil, nil) do |_, result|
          Gio::AppInfo.launch_default_for_uri_finish(result)
        rescue GLib::ErrorInfo => e
          warn "puri: can't open #{url}: #{e.message}"
        end
      end
      private_class_method :browse
    end
  end
end
