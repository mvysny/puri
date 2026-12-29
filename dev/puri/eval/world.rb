# frozen_string_literal: true

require 'date'
require 'fileutils'

module Puri
  module Eval
    # Pikuri's demo world, as the eval runs in it: `~/Documents` from `dev/demo-home/build` and
    # the Thunderbird testbed's profile, both built today.
    #
    #   world = World.new(pikuri: '~/work/my/pikuri', documents: '~/Documents')
    #   world.guard!                  # raises unless built today
    #   world.reset(memory: true)     # Notes/ as built, plus the seeded PURI.md
    #   world.notes                   # => {"Notes/shopping.md" => "…"}, what changed since the reset
    class World
      # A world the eval can't run in.
      class Error < StandardError; end

      # @return [Pikuri::Demo::Facts] the facts the world was built from
      attr_reader :facts

      # @param pikuri [String] pikuri's source checkout
      # @param documents [String] the demo home's documents folder
      # @param profile_dir [String, nil] the testbed's Thunderbird profile; nil to discover it, as
      #   the eval's config has Core do
      def initialize(pikuri:, documents:, profile_dir: nil)
        @pikuri = File.expand_path(pikuri)
        @documents = File.expand_path(documents)
        @profile_dir = profile_dir
        require File.join(@pikuri, 'dev/demo-home/builder/facts')
        @facts = Pikuri::Demo::Facts.new(today: Date.today)
        @baseline = read_notes
      end

      # The profile counts as much as the documents: a real one would send the user's own mail to
      # every model, and keep it with the results.
      #
      # @return [void]
      # @raise [Error] unless the documents and the profile are pikuri's demo, built today
      # @raise [Pikuri::Thunderbird::Profile::DiscoveryError] when it can't tell which profile is used
      def guard!
        profile = Pikuri::Thunderbird::Profile.discover(profile_dir: @profile_dir)
        raise Error, 'no Thunderbird profile; build the testbed' unless profile

        built_today!(@documents, 'demo home')
        built_today!(profile.dir, 'demo Thunderbird profile')
      end

      # The home address, as the seeded memory note states it.
      #
      # @return [String]
      def memory_note = "# Memory\n\n- Home address: #{facts.owner.address}\n"

      # Puts the world back as built: `Notes/` as the build wrote it, and the memory note seeded
      # unless `memory` is false.
      #
      # @param memory [Boolean] whether `Notes/PURI.md` holds the home address
      # @return [void]
      def reset(memory:)
        notes = File.join(@documents, 'Notes')
        read_notes.each_key { |path| FileUtils.rm_f(File.join(@documents, path)) unless @baseline.key?(path) }
        @baseline.each { |path, text| File.write(File.join(@documents, path), text) }
        File.write(File.join(notes, 'PURI.md'), memory_note) if memory
        @seeded = memory ? @baseline.merge('Notes/PURI.md' => memory_note) : @baseline
      end

      # @return [Hash{String => String}] each note added or changed since {#reset}, by its path
      #   under the documents folder
      def notes = read_notes.reject { |path, text| @seeded[path] == text }

      # @return [String] `Notes/PURI.md`'s text, "" when there is none
      def memory = read_notes.fetch('Notes/PURI.md', '')

      private

      # @param dir [String]
      # @param what [String] what it should be, for the error
      # @return [void]
      # @raise [Error] unless pikuri's build marked it today
      def built_today!(dir, what)
        marker = File.join(dir, '.pikuri-demo')
        raise Error, "#{dir} isn't pikuri's #{what}" unless File.exist?(marker)

        built = File.mtime(marker).to_date
        raise Error, "#{dir} was built on #{built}; rebuild it today (one run, one day)" if built != Date.today
      end

      # @return [Hash{String => String}] every file under Notes/, by its path under the documents folder
      def read_notes
        Dir.glob(File.join(@documents, 'Notes', '**', '*')).select { File.file?(_1) }.to_h do |file|
          [file.delete_prefix("#{@documents}/"), File.read(file, encoding: 'UTF-8', invalid: :replace)]
        end
      end
    end
  end
end
