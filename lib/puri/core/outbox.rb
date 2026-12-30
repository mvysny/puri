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
    #   outbox.stage('mailto:mira@lumo.example?…&References=…') # => "file:///…/temp-3f9c…/reply.eml"
    #   outbox.stage('puri:event?title=Dentist&start=…')        # => "file:///…/temp-8a1d…/event.ics"
    #
    # A file goes beside the profile's own, where Thunderbird can read it. The snap's goes in the
    # snap's own folder, since the snap can't read a hidden one such as `~/.cache`; so does a file with
    # mail off, or no telling which profile is the user's, when that folder is there, else it goes in
    # Puri's cache. In a Flatpak it goes in Puri's cache always: the profile is read-only there, and
    # the desktop's portal shares the file. It is removed when Puri exits, as the user may click an
    # hour from now and the app reads it only then.
    class Outbox
      # @return [String] the snap Thunderbird's own folder, which exists once it has run
      SNAP = File.dirname(ThunderbirdDesktop::Profile::SNAP_ROOT)

      # @return [Logger]
      LOGGER = Pikuri.logger_for('Outbox')

      # @param thunderbird [Puri::Core::Config::ThunderbirdTable, nil] whose profile the files go to;
      #   nil when mail is off
      # @param sandboxed [Boolean] whether Puri runs as a Flatpak
      # @param snap [String] {SNAP}; a spec's own instead
      def initialize(thunderbird, sandboxed: Puri.flatpak?, snap: SNAP)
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

        path = keep(content, ext)
        "file://#{path.split('/').map { URI.encode_uri_component(_1) }.join('/')}"
      end

      private

      # @return [ThunderbirdDesktop::Profile, nil] the one the files go to; nil too when it can't
      #   be told, as the mail app may still take the draft
      def profile
        return unless @thunderbird

        ThunderbirdDesktop::Profile.discover(profile_dir: @thunderbird.profile_dir)
      rescue ThunderbirdDesktop::ProfileError => e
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
        base = shared unless @sandboxed
        return Pikuri::Paths.new_temp.to_s unless base

        outbox = File.join(base, 'pikuri-outbox')
        FileUtils.mkdir_p(outbox, mode: 0o700)
        Dir.mktmpdir('temp-', outbox).tap do |dir|
          Pikuri::Finalizers.register { FileUtils.rm_rf(dir) }
        end
      end

      # @return [String, nil] a folder Thunderbird can read: the profile, or the snap's own for the
      #   snap's; without a profile, the snap's when it's there
      def shared
        found = profile
        return found.dir if found && !found.snap?

        @snap if File.directory?(@snap)
      end
    end
  end
end
