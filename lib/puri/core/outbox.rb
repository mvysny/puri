# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'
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
    # such as `~/.cache`. With mail off, or no telling which profile is the user's, it goes in the
    # snap's own folder when there is one, else in Puri's cache. In a Flatpak it goes in Puri's cache
    # always: the profile is read-only there, and the desktop's portal shares the file. It is removed
    # when Puri exits, as the user may click an hour from now and the app reads it only then.
    class Outbox
      # @return [String] what a Flatpak's sandbox has at its root
      FLATPAK = '/.flatpak-info'

      # @return [String] the snap Thunderbird's own folder, which exists once it has run
      SNAP = File.dirname(Pikuri::Thunderbird::Profile::SNAP_ROOT)

      # @return [Logger]
      LOGGER = Pikuri.logger_for('Outbox')

      # @param thunderbird [Puri::Core::Config::ThunderbirdTable, nil] whose profile the files go to;
      #   nil when mail is off
      # @param sandboxed [Boolean] whether Puri runs as a Flatpak
      # @param snap [String] {SNAP}; a spec's own instead
      def initialize(thunderbird, sandboxed: File.exist?(FLATPAK), snap: SNAP)
        @thunderbird = thunderbird
        @sandboxed = sandboxed
        @snap = snap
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

      # @return [Pikuri::Thunderbird::Profile, nil] the one the files go to; nil too when it can't
      #   be told, as the mail app may still take the draft
      def profile
        return if @sandboxed || !@thunderbird

        Pikuri::Thunderbird::Profile.discover(profile_dir: @thunderbird.profile_dir)
      rescue Pikuri::Thunderbird::Profile::DiscoveryError => e
        LOGGER.warn("a draft's file goes outside Thunderbird's profile: #{e.message}")
        nil
      end

      # The "Open With" dialog shows the file's name to the user.
      #
      # @param content [String]
      # @param ext [String]
      # @return [String] the path of a file of Puri's own
      def keep(content, ext)
        path = File.join(folder, "#{ext == 'ics' ? 'event' : 'reply'}.#{ext}")
        File.binwrite(path, content)
        path
      end

      # @return [String] a new folder, removed when Puri exits
      def folder
        return Pikuri::Paths.new_temp.to_s if @sandboxed || !File.directory?(@snap)

        outbox = File.join(@snap, 'pikuri-outbox')
        FileUtils.mkdir_p(outbox, mode: 0o700)
        Dir.mktmpdir('temp-', outbox).tap do |dir|
          Pikuri::Finalizers.register { FileUtils.rm_rf(dir) }
        end
      end
    end
  end
end
