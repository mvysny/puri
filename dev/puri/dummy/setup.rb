# frozen_string_literal: true

module Puri
  module Dummy
    # Canned settings and checks for {Backend}'s UI, answering as `Puri::Setup::Backend` does but
    # touching no file, no server and no download:
    #
    #   setup = Setup.new { |event| client.deliver(event) }
    #   setup.check               # a model server that answers, dictation's model missing, …
    #   setup.fix('dictation')    # "downloads" it, in `pace` × 20 seconds
    #   setup.saved               # => what #save_settings took last
    #
    # A server whose address has `off` in it refuses the connection. Core checks the settings saved.
    #
    # Thread-safe.
    class Setup
      include Protocol::SetupBackend

      # @return [Integer] bytes of the model it "downloads"
      SIZE = 487_601_967

      # @return [String]
      MAIL = "Thunderbird's global search is off, so Puri finds no mail: in Thunderbird, Settings → General → " \
             'Enable Global Search and Indexer.'

      # @return [String]
      DOCUMENTS = "GNOME's file index is still reading your files, so Puri may miss the newest."

      # @return [Puri::Protocol::Settings]
      attr_reader :saved

      # @param pace [Float] seconds each check, and each step of a download, takes
      # @yieldparam event [Data] a {Protocol} event, on whichever thread caused it
      # @yieldreturn [void]
      def initialize(pace: 0.2, &listener)
        @pace = pace
        @listener = listener
        @lock = Monitor.new
        @threads = ThreadGroup.new
        @downloaded = 0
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
        return unless check == 'dictation' && @fixing.nil?

        @fixing = start do
          until @downloaded >= SIZE
            @lock.synchronize { @downloaded = [@downloaded + (SIZE / 20), SIZE].min }
            publish
            sleep @pace
          end
          @fixing = nil
          publish
        end
      end

      # (see Puri::Protocol::SetupBackend#cancel_fix)
      def cancel_fix(_check)
        @fixing&.kill&.join
        @fixing = nil
        publish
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
          (dictation if @saved.dictation),
          (check_for('mail', 'todo', MAIL) if @saved.mail),
          (check_for('documents', 'note', DOCUMENTS) if @saved.documents)
        ].compact
        @listener.call(Protocol::ChecksChanged.new(checks:, running:))
      end

      # @return [Puri::Protocol::Check]
      def dictation
        name = @saved.dictation_model
        return check_for('dictation', 'done', "Dictation's model, #{name}") if @downloaded >= SIZE

        text = "Dictation's model, #{name}, isn't downloaded."
        if @fixing
          return check_for('dictation', 'busy', "#{text} #{@downloaded / 1_000_000} MB of #{SIZE / 1_000_000} MB",
                           progress: @downloaded.fdiv(SIZE))
        end
        check_for('dictation', 'todo', text, action: 'Download it from Hugging Face')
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
