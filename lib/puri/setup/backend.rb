# frozen_string_literal: true

require 'monitor'

module Puri
  module Setup
    # The settings and the {Checks} for the windows, on the user's config file. It needs no working
    # config, so it answers when {Core::PikuriCore} couldn't be built:
    #
    #   backend = Backend.new { |event| client.deliver(event) }   # called on any thread
    #   backend.check                 # ChecksChanged after each group of checks, on their thread
    #   backend.fix('dictation')      # ChecksChanged as it downloads
    #   backend.close                 # stops both
    #
    # Thread-safe.
    class Backend
      include Protocol::SetupBackend

      # @return [Float] seconds between two reports of a download's progress
      PROGRESS_SECONDS = 0.2

      # @param env [#[]] where the config, and what the checks look at, are found
      # @yieldparam event [Data] a {Protocol} event, on whichever thread caused it
      # @yieldreturn [void]
      def initialize(env: ENV, &listener)
        raise ArgumentError, 'the setup Backend needs a listener block' unless listener

        @env = env
        @listener = listener
        @lock = Monitor.new
        @found = {}
        @busy = {}
        @fixing = {}
        @tests = ThreadGroup.new
        @again = false
      end

      # (see Puri::Protocol::SetupBackend#load_settings)
      def load_settings
        Core::SettingsFile.load(env: @env)
      rescue Core::Config::Error
        nil
      end

      # (see Puri::Protocol::SetupBackend#save_settings)
      def save_settings(settings)
        Core::SettingsFile.save(settings, env: @env)
        []
      rescue Core::Config::Error => e
        e.plain
      rescue SystemCallError => e
        ["Can't write #{Core::Config.user_path(env: @env)}: #{e.message}"]
      end

      # (see Puri::Protocol::SetupBackend#test_server)
      def test_server(server)
        @tests.add(Thread.new do
          models = ModelServer.new(server.url.to_s, api_key: server.api_key).models
          @listener.call(Protocol::ServerTested.new(server:, models:, mistake: nil))
        rescue ModelServer::Error => e
          @listener.call(Protocol::ServerTested.new(server:, models: [], mistake: e.message))
        rescue StandardError => e
          warn "puri: #{e.full_message}"
          @listener.call(Protocol::ServerTested.new(server:, models: [], mistake: "#{e.class}: #{e.message}"))
        end)
      end

      # (see Puri::Protocol::SetupBackend#check)
      def check
        @lock.synchronize do
          @again = true
          @checking ||= Thread.new do
            Thread.current.priority = -3 # as a turn's, so the main loop stays smooth (`R_gvl_main_loop`)
            run while again?
          end
        end
      end

      # (see Puri::Protocol::SetupBackend#fix)
      def fix(check)
        @lock.synchronize do
          found = @found.values.flatten.find { _1.id == check }
          return if found&.fix.nil? || @fixing.key?(check)

          report(found, nil)
          @fixing[check] = Thread.new { fixed(found, attempt(found)) }
        end
      end

      # (see Puri::Protocol::SetupBackend#cancel_fix)
      def cancel_fix(check)
        thread = @lock.synchronize { @fixing[check] } or return
        thread.kill.join
        @lock.synchronize { @busy.delete(check) if @fixing.delete(check) }
        publish
        self.check
      end

      # Stops the checks, the tests and the fixes, and waits until they're gone.
      #
      # @return [void]
      def close
        threads = @lock.synchronize { [@checking, *@fixing.values, *@tests.list].compact }
        threads.each(&:kill).each(&:join)
      end

      private

      # @return [Boolean] whether a run was asked for since the last one began; when not, the thread
      #   asking is done
      def again?
        @lock.synchronize do
          again = @again
          @again = false
          @checking = nil unless again
          again
        end
      end

      # @return [void]
      def run
        checks = Checks.new(Core::Config.from_h(Core::Config.read(env: @env), env: @env), env: @env)
        @lock.synchronize { @found.keep_if { |group, _| checks.groups.include?(group) } }
        checks.groups.each_with_index do |group, i|
          results = group_results(checks, group)
          @lock.synchronize do
            @found[group] = results
            @found = checks.groups.filter_map { |key| [key, @found[key]] if @found.key?(key) }.to_h
            publish(running: i < checks.groups.size - 1)
          end
        end
      rescue Core::Config::Error => e
        fail_run("Puri's settings have a mistake. #{e.plain.join(' ')}")
      rescue StandardError => e
        warn "puri: #{e.full_message}"
        fail_run("Puri couldn't check anything: #{e.class}: #{e.message}")
      end

      # @param text [String] why there's nothing else to show
      # @return [void]
      def fail_run(text)
        @lock.synchronize do
          @found = { config: [Check.todo(text, id: 'config', about: 'config')] }
          publish
        end
      end

      # @param checks [Puri::Setup::Checks]
      # @param group [Symbol]
      # @return [Array<Puri::Setup::Check>] one that says so when the checking itself fails
      def group_results(checks, group)
        checks.run(group)
      rescue StandardError => e
        warn "puri: #{e.full_message}"
        [Check.todo("Puri couldn't check this: #{e.class}: #{e.message}", id: group.to_s, about: group.to_s)]
      end

      # @param check [Puri::Setup::Check] one with a fix
      # @return [Puri::Setup::Check] what it ended as
      def attempt(check)
        reported = 0
        check.fix.call(lambda do |fetched, total|
          now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
          next if now - reported < PROGRESS_SECONDS

          reported = now
          report(check, "#{Terminal.size(fetched)} of #{Terminal.size(total)}", fetched.fdiv([total, 1].max))
        end)
      rescue StandardError => e
        warn "puri: #{e.full_message}"
        Check.todo("#{check.text} #{check.action} failed: #{e.class}: #{e.message}", id: check.id, about: check.about)
      end

      # Shows a check as being fixed.
      #
      # @param check [Puri::Setup::Check]
      # @param detail [String, nil] how far it is
      # @param progress [Float, nil]
      # @return [void]
      def report(check, detail, progress = nil)
        @lock.synchronize do
          @busy[check.id] = Protocol::Check.new(id: check.id, about: check.about, state: 'busy',
                                                text: [check.text, detail].compact.join(' '), progress:)
          publish
        end
      end

      # @param check [Puri::Setup::Check]
      # @param result [Puri::Setup::Check]
      # @return [void]
      def fixed(check, result)
        @lock.synchronize do
          @busy.delete(check.id)
          @fixing.delete(check.id)
          @found.transform_values! { |checks| checks.map { _1.id == check.id ? result : _1 } }
          publish(running: !@checking.nil?)
          # A run under way may have looked before the fix.
          self.check if @checking
        end
      end

      # @param running [Boolean]
      # @return [void]
      def publish(running: false)
        @lock.synchronize do
          checks = @found.values.flatten.map { @busy[_1.id] || _1.to_protocol }
          @listener.call(Protocol::ChecksChanged.new(checks:, running:))
        end
      end
    end
  end
end
