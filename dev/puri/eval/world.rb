# frozen_string_literal: true

require 'date'
require 'fileutils'

module Puri
  module Eval
    # The demo world, as the eval runs in it: `~/Documents`, which pikuri's `dev/demo-home/build`
    # built today, and the mail and calendar around them ({Mailbox}).
    #
    #   world = World.new(pikuri: '~/work/my/pikuri', documents: '~/Documents')
    #   world.guard!                  # raises unless built today
    #   world.write_mailbox(dir)      # => ThunderbirdDesktop::Profile, made up
    #   world.reset(memory: true)     # Notes/ as built, plus the seeded PURI.md
    #   world.notes                   # => {"Notes/shopping.md" => "…"}, what changed since the reset
    class World
      # A world the eval can't run in.
      class Error < StandardError; end

      # @return [Puri::Eval::Facts] the facts the world is built from
      attr_reader :facts

      # @param pikuri [String] pikuri's source checkout
      # @param documents [String] the demo home's documents folder
      def initialize(pikuri:, documents:)
        @pikuri = File.expand_path(pikuri)
        @documents = File.expand_path(documents)
        %w[facts converter].each { require File.join(@pikuri, 'dev/demo-home/builder', _1) }
        @facts = Facts.new(Pikuri::Demo::Facts.new(today: Date.today))
        @baseline = read_notes
      end

      # @return [void]
      # @raise [Error] unless the documents are pikuri's demo home, built today: the user's own would
      #   go to every model, and stay with the results
      def guard!
        marker = File.join(@documents, '.pikuri-demo')
        raise Error, "#{@documents} isn't pikuri's demo home" unless File.exist?(marker)

        built = File.mtime(marker).to_date
        return if built == Date.today

        raise Error, "#{@documents} was built on #{built}; rebuild it today (one run, one day)"
      end

      # The mail and the calendar, whose config must name the profile, or Core would read the user's own.
      #
      # @param dir [String] where the profile goes
      # @return [ThunderbirdDesktop::Profile]
      def write_mailbox(dir)
        Mailbox.new(facts, documents: @documents, converter: Pikuri::Demo::Converter.shared).write(dir)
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

      # @return [Hash{String => String}] every file under Notes/, by its path under the documents folder
      def read_notes
        Dir.glob(File.join(@documents, 'Notes', '**', '*')).select { File.file?(_1) }.to_h do |file|
          [file.delete_prefix("#{@documents}/"), File.read(file, encoding: 'UTF-8', invalid: :replace)]
        end
      end
    end
  end
end
