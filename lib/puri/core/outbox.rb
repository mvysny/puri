# frozen_string_literal: true

require 'uri'

module Puri
  module Core
    # Turns a draft's button into what the desktop opens, once the user clicks it:
    #
    #   outbox = Outbox.new(config.thunderbird)
    #   outbox.stage('mailto:jana@example.com?subject=Hi')      # => the same: the mail app takes it as it is
    #   outbox.stage('mailto:mira@lumo.example?…&References=…') # => "file:///…/handoff-3f9c….eml"
    #   outbox.stage('puri:event?title=Dentist&start=…')        # => "file:///…/handoff-8a1d….ics"
    #                                                           #    or in a Flatpak "file:///…/event.ics"
    #
    # A file goes where pikuri puts Thunderbird's hand-offs, since the snap can't read a hidden folder
    # such as `~/.cache`. In a Flatpak it goes in Puri's own cache: the profile is read-only there, and
    # the desktop's portal shares the file. It is removed when Puri exits, as the user may click an
    # hour from now and the app reads it only then.
    class Outbox
      # @return [String] what a Flatpak's sandbox has at its root
      FLATPAK = '/.flatpak-info'

      # @param thunderbird [Puri::Core::Config::ThunderbirdTable, nil] whose profile the files go to;
      #   nil, and they go in Puri's own cache
      # @param sandboxed [Boolean] whether Puri runs as a Flatpak
      def initialize(thunderbird, sandboxed: File.exist?(FLATPAK))
        @thunderbird = thunderbird
        @sandboxed = sandboxed
      end

      # @param uri [String] a {Protocol::Handoff}'s
      # @return [String] a `mailto:` or a `file:` URI
      # @raise [ArgumentError] for a URI outside the hand-offs' vocabulary
      # @raise [SystemCallError] when the file can't be written
      def stage(uri)
        content, ext = Handoff.file(uri)
        return uri unless content

        path = profile&.stage(content, ext) || keep(content, ext)
        "file://#{path.split('/').map { URI.encode_uri_component(_1) }.join('/')}"
      end

      private

      # @return [Pikuri::Thunderbird::Profile, nil] the one the files go to
      def profile
        return if @sandboxed || !@thunderbird

        Pikuri::Thunderbird::Profile.discover(profile_dir: @thunderbird.profile_dir)
      end

      # The "Open With" dialog shows the file's name to the user.
      #
      # @param content [String]
      # @param ext [String]
      # @return [String] the path of a file of Puri's own
      def keep(content, ext)
        path = Pikuri::Paths.new_temp.join("#{ext == 'ics' ? 'event' : 'reply'}.#{ext}").to_s
        File.binwrite(path, content)
        path
      end
    end
  end
end
