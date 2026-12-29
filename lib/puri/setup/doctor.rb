# frozen_string_literal: true

module Puri
  module Setup
    # The checks `bin/setup` runs once the packages and the gems are in, each with its fix:
    #
    #   ✓ Puri is on your desktop: Super+Alt+Space opens it
    #   ✓ The config, ~/.config/puri/config.json
    #   ✓ The model, ggml-org/Qwen3.5-4B-GGUF:Q4_K_M, on http://127.0.0.1:8080
    #   ✓ whisper-cli, /usr/bin/whisper-cli, which dictation runs on
    #   ✓ Dictation's model, ggerganov/whisper.cpp:ggml-small.bin
    #   ✓ podman, /usr/bin/podman, which reads the office files GNOME's file index doesn't hold
    #   ✗ Thunderbird's global search is off, so Puri finds no mail: in Thunderbird, …
    #   ✓ Your documents, ~/Documents, in GNOME's file index
    #
    #   One thing above, marked ✗, needs you. Run bin/setup again once it's done.
    #
    #   exit Doctor.new.run
    #
    # The desktop entry and the config are its own; the rest are the {Checks} the config asks for, each
    # printed, or asked about when it has a fix. A broken config stops the checks after it.
    # The config is written only when there is none, the install guide's `docs/config.json` as it is.
    class Doctor
      # @return [String] where `bin/setup` and Puri live
      ROOT = File.expand_path('../../..', __dir__)

      # @param terminal [Puri::Setup::Terminal]
      # @param env [#[]] where the XDG folders, `HOME`, the hub cache's and `HF_ENDPOINT` come from
      def initialize(terminal: Terminal.new, env: ENV)
        @terminal = terminal
        @env = env
        @hotkey = nil
      end

      # @return [Integer] the exit status: 0 when nothing needs the user, 1 when something does,
      #   130 after Ctrl+C
      def run
        desktop
        config = self.config
        if config
          checks = Checks.new(config, env: @env)
          checks.groups.each { |group| checks.run(group).each { show(_1) } }
        end
        finish
      rescue Interrupt
        @terminal.say("\nStopped. Run bin/setup again to carry on where it stopped.")
        130
      end

      private

      # @return [void]
      def desktop
        install = Install.new(env: @env)
        if install.installed?
          @hotkey = install.hotkey
          return @terminal.done('Puri is on your desktop, with no shortcut to open it') unless @hotkey

          return @terminal.done("Puri is on your desktop: #{Install.label(@hotkey)} opens it")
        end
        elsewhere = install.present?
        hotkey = elsewhere ? install.hotkey : Install::DEFAULT_HOTKEY
        question = if elsewhere
                     "Puri's shortcut starts another copy of Puri. Point it at this one, in #{tilde(ROOT)}?"
                   else
                     "Put Puri on your desktop? #{Install.label(hotkey)} will open it, and it starts, hidden, " \
                       'when you log in, so even the first press is quick.'
                   end
        unless @terminal.ask?(question)
          return @terminal.note("Puri's shortcut starts another copy of Puri.") if elsewhere

          return @terminal.todo('Puri isn\'t on your desktop: bundle exec rake install AUTOSTART=1, in ' \
                                "#{tilde(ROOT)}, puts it there.")
        end
        written = install.write(hotkey:, autostart: elsewhere ? install.autostart? : true)
        @hotkey = hotkey
        @terminal.done("Puri is on your desktop#{": #{Install.label(hotkey)} opens it" if hotkey}. " \
                       "Wrote #{written.map { tilde(_1) }.join(', ')}.")
      rescue GSettings::Error, ArgumentError => e
        @terminal.todo("Puri can't go on your desktop: #{e.message}")
      end

      # @return [Puri::Core::Config, nil] nil when it is broken
      def config
        path = Core::Config.user_path(env: @env)
        wrote = Core::Config.create(env: @env)
        config = Core::Config.load(env: @env)
        if wrote
          @terminal.done("Wrote the config, #{tilde(path)}: every feature is on but web search. " \
                         "#{Checks::SITE}/tools.html says what each sends out of your computer, and how to turn it " \
                         'off.')
        else
          @terminal.done(File.file?(path) ? "The config, #{tilde(path)}" : 'The config')
        end
        config
      rescue Core::Config::Error => e
        @terminal.todo("The config has a mistake, so Puri won't start: #{e.message}")
        nil
      end

      # Prints a check; one with a fix is asked about first, and prints as what the fix made of it.
      #
      # @param check [Puri::Setup::Check]
      # @return [void]
      def show(check)
        if check.action && @terminal.ask?("#{check.text} #{check.action}?")
          bar = nil
          check = check.fix.call(lambda do |fetched, total|
            bar ||= @terminal.progress(total, fetched)
            bar.update(fetched)
          end)
          check.state == 'done' ? bar&.finish : bar&.stop
        end
        case check.state
        when 'done' then @terminal.done(check.text)
        when 'note' then @terminal.note(check.text)
        when 'todo' then @terminal.todo(check.text)
        end
      end

      # @return [Integer] the exit status
      def finish
        @terminal.say('')
        todos = @terminal.todos
        if todos.zero?
          how = @hotkey ? "press #{Install.label(@hotkey)}" : "run gapplication launch #{Install::APP_ID}"
          @terminal.say("Puri is ready: #{how}, and ask it something.")
          return 0
        end
        @terminal.say("#{todos == 1 ? 'One thing' : "#{todos} things"} above, marked ✗, need#{'s' if todos == 1} " \
                      "you. Run bin/setup again once #{todos == 1 ? "it's" : "they're"} done.")
        1
      end

      # @param path [String]
      # @return [String]
      def tilde(path) = Terminal.tilde(path)
    end
  end
end
