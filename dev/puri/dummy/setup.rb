# frozen_string_literal: true

module Puri
  module Dummy
    # Canned settings and checks for {Backend}'s UI, answering as `Puri::Setup::Backend` does but
    # touching no file and no server:
    #
    #   setup = Setup.new { |event| client.deliver(event) }
    #   setup.check               # a model server that answers, documents out of the index, …
    #   setup.fix('documents')    # "adds" them, in `pace` × 5 seconds
    #   setup.saved               # => what #save_settings took last
    #
    # A server whose address has `off` in it refuses the connection. Core checks the settings saved.
    #
    # Thread-safe.
    class Setup
      include Protocol::SetupBackend

      # @return [String]
      MAIL = "Thunderbird's global search is off, so Puri finds no mail: in Thunderbird, Settings → General → " \
             'Turn on search across all email accounts.'

      # @return [String]
      DOCUMENTS = "GNOME's file index leaves out ~/Documents, your documents folder, so Puri can't search it."

      # @return [String] once {#fix} has been at it
      ADDED = "Added ~/Documents to GNOME's Search Locations. The index takes a while to read it."

      # @return [Puri::Protocol::Settings]
      attr_reader :saved

      # @param pace [Float] seconds each check takes, and a fix five times that
      # @param release [String, nil] the version of a newer Puri; nil for none
      # @yieldparam event [Data] a {Protocol} event, on whichever thread caused it
      # @yieldreturn [void]
      def initialize(pace: 0.2, release: nil, &listener)
        @pace = pace
        @listener = listener
        @release = release
        @lock = Monitor.new
        @threads = ThreadGroup.new
        @added = false
        example = JSON.parse(File.read(Core::Config::EXAMPLE))
        @saved = in_scratch_home do |env|
          Core::Config.write(example, env:)
          Core::SettingsFile.load(env:)
        end
      end

      # (see Puri::Protocol::SetupBackend#load_settings)
      def load_settings = @saved

      # (see Puri::Protocol::SetupBackend#save_settings)
      def save_settings(settings)
        in_scratch_home { |env| Core::Config.from_h(Core::SettingsFile.to_h(settings), env:) }
        @saved = settings
        []
      rescue Core::Config::Error => e
        e.plain
      end

      # (see Puri::Protocol::SetupBackend#test_server)
      def test_server(server)
        start do
          sleep @pace
          off = server.url.to_s.include?('off')
          @listener.call(Protocol::ServerTested.new(server:, models: off ? [] : %w[Ornith-1.5 Qwen3.5-4B],
                                                    mistake: ('connection refused' if off)))
        end
      end

      # (see Puri::Protocol::SetupBackend#check)
      def check
        start do
          publish(running: true)
          sleep @pace
          publish
        end
      end

      # (see Puri::Protocol::SetupBackend#fix)
      def fix(check)
        return unless check == 'documents' && !@added && @fixing.nil?

        @fixing = start do
          publish
          sleep @pace * 5
          @added = true
          @fixing = nil
          publish
        end
      end

      # (see Puri::Protocol::SetupBackend#newer_release)
      def newer_release
        Protocol::Release.new(version: @release, page: 'https://github.com/mvysny/puri/releases') if @release
      end

      # @return [void]
      def close = @threads.list.each(&:kill).each(&:join)

      private

      # A home with a Documents folder, as the default settings need one and the machine's own, CI's
      # say, may have none.
      #
      # @yieldparam env [Hash{String => String}] see `Core::Config.load`
      # @yieldreturn [Object]
      # @return [Object] what the block returns
      def in_scratch_home
        Dir.mktmpdir do |home|
          FileUtils.mkdir_p(File.join(home, 'Documents'))
          yield({ 'XDG_CONFIG_HOME' => home, 'HOME' => home })
        end
      end

      # @yieldreturn [void]
      # @return [Thread]
      def start(&) = Thread.new(&).tap { @threads.add(_1) }

      # @param running [Boolean]
      # @return [void]
      def publish(running: false)
        server = @saved.servers.first
        checks = [
          (check_for("server:#{server.id}", 'done', "The model, Qwen3.5-4B, on #{server.url}") if server),
          (check_for('dictation', 'done', "Dictation, on #{@saved.dictation_url}") if @saved.dictation),
          (check_for('mail', 'todo', MAIL) if @saved.mail),
          (documents if @saved.documents)
        ].compact
        @listener.call(Protocol::ChecksChanged.new(checks:, running:))
      end

      # @return [Puri::Protocol::Check]
      def documents
        return check_for('documents', 'note', ADDED) if @added
        return check_for('documents', 'busy', DOCUMENTS) if @fixing

        check_for('documents', 'todo', DOCUMENTS, action: "Add it to the index's Search Locations")
      end

      # @param about [String] its id too
      # @param state [String]
      # @param text [String]
      # @param more [Hash{Symbol => Object}]
      # @return [Puri::Protocol::Check]
      def check_for(about, state, text, **more) = Protocol::Check.new(id: about, about:, state:, text:, **more)
    end
  end
end
