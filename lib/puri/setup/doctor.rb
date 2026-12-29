# frozen_string_literal: true

require 'fileutils'

module Puri
  module Setup
    # The checks `bin/setup` runs once the packages and the gems are in, each with its fix:
    #
    #   ✓ Puri is on your desktop: Super+Alt+Space opens it
    #   ✓ The config, ~/.config/puri/config.toml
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
    # The config decides the rest: each `[[server]]` is asked for the models it names on it
    # ({ModelServer}), and dictation's is downloaded where Puri runs it ({Whisper}); Thunderbird and
    # the documents, and what reads an office file from either ({Converter}), are checked where it
    # turns them on. A broken config stops the checks after it.
    # The config is written only when there is none, the install guide's `docs/config.toml` as it is.
    class Doctor
      # @return [String] the web page, whose `server.html` the advice links to
      SITE = 'https://puri-ai.de'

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
          served(config)
          dictation(config.dictation) if config.dictation && !config.dictation.url
          Converter.new(env: @env).check(@terminal) if config.thunderbird || config.documents
          mail(config.thunderbird) if config.thunderbird
          documents(config.documents.folder) if config.documents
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
        wrote = !Core::Config.exists?(env: @env)
        if wrote
          FileUtils.mkdir_p(File.dirname(path))
          FileUtils.cp(Core::Config::EXAMPLE, path)
        end
        config = Core::Config.load(env: @env)
        if wrote
          @terminal.done("Wrote the config, #{tilde(path)}: every feature is on but web search, and each part says " \
                         'what it does and what it sends out of your computer. To read it: ' \
                         "gnome-text-editor #{tilde(path)}")
        else
          @terminal.done(File.file?(path) ? "The config, #{tilde(path)}" : 'The config')
        end
        config
      rescue Core::Config::Error => e
        @terminal.todo("The config has a mistake, so Puri won't start: #{e.message}")
        nil
      end

      # @param config [Puri::Core::Config]
      # @return [void]
      def served(config)
        config.llms.group_by { [_1.server, _1.api_key] }.each do |(url, key), llms|
          server = ModelServer.new(url, api_key: key)
          llms.map(&:model).uniq.each { model(server, url, _1) }
        rescue ModelServer::Error => e
          @terminal.todo("Puri can't ask the model's server, #{url}, for its models: #{e.message}. " \
                         "#{SITE}/server.html says how to run one, and where its key goes.")
        end
      end

      # @param server [Puri::Setup::ModelServer]
      # @param url [String] its
      # @param model [String]
      # @return [void]
      # @raise [Puri::Setup::ModelServer::Error]
      def model(server, url, model)
        if (other = server.instead_of(model))
          return @terminal.note("The model's server, #{url}, runs only #{other}, and answers with it, not with " \
                                "#{model}, which the config names under [[llm]]. Change one to match the other: " \
                                "#{SITE}/models.html says how.")
        end
        return @terminal.done("The model, #{model}, on #{url}") if server.serves?(model)

        others = server.models
        only = ", only #{some(others)}" unless others.empty?
        @terminal.todo("The model's server, #{url}, has no #{model}#{only}; the config names it under [[llm]].")
      end

      # @param names [Array<String>]
      # @return [String] the first few, and how many more
      def some(names) = names.size > 4 ? "#{names.first(3).join(', ')} and #{names.size - 3} more" : names.join(', ')

      # @param table [Puri::Core::Config::DictationTable] one with no `url`
      # @return [void]
      def dictation(table)
        Whisper.new(env: @env).check(@terminal)
        cache = Core::HubCache.new(env: @env)
        return @terminal.done("Dictation's model, #{table.model}") if cache.file(table.model)

        download(table.model, HubDownload.new(cache, env: @env))
      end

      # @param model [String] `org/repo:file`
      # @param hub [Puri::Setup::HubDownload]
      # @return [void]
      def download(model, hub)
        plan = hub.file(model)
        left = plan.size - plan.fetched
        size = Terminal.size(left)
        size = "#{size} of #{Terminal.size(plan.size)} left" if plan.fetched.positive?
        unless @terminal.ask?("Dictation's model, #{model}, isn't downloaded. Download it from Hugging Face, #{size}?")
          return @terminal.todo("Dictation's model, #{model}, isn't downloaded: bin/setup downloads it.")
        end

        bar = @terminal.progress(plan.size, plan.fetched)
        hub.fetch(plan) { bar.update(_1) }
        bar.finish
        @terminal.done("Dictation's model, #{model}, downloaded")
      rescue HubDownload::Error => e
        bar&.stop
        @terminal.todo("Dictation's model, #{model}, didn't download: #{e.message}")
      end

      # @param table [Puri::Core::Config::ThunderbirdTable]
      # @return [void]
      def mail(table)
        profile = Pikuri::Thunderbird::Profile.discover(profile_dir: table.profile_dir)
        unless profile&.mail_account?
          return @terminal.note('Thunderbird has no mail account here, so Puri reads no mail, contacts or calendar. ' \
                                'Add yours in Thunderbird, then run bin/setup again; or, to go without, put ' \
                                'enabled = false under [thunderbird] in the config.')
        end

        if !profile.gloda_indexing?
          @terminal.todo("Thunderbird's global search is off, so Puri finds no mail: in Thunderbird, Settings → " \
                         'General → Enable Global Search and Indexer.')
        elsif !profile.gloda?
          @terminal.note("Thunderbird hasn't indexed your mail yet, so Puri finds none: leave Thunderbird open a " \
                         'while, then run bin/setup again.')
        else
          @terminal.done("Thunderbird's mail index, in #{tilde(profile.dir)}")
        end
        Calendars.uncached(profile.prefs_path).each do |name|
          @terminal.todo("The calendar “#{name}” keeps no copy on your disk, so Puri can't read it: in Thunderbird, " \
                         'right-click it, then Properties → Offline Support.')
        end
      rescue Pikuri::Thunderbird::Profile::DiscoveryError => e
        @terminal.todo("Puri can't tell which Thunderbird profile to read: #{e.message} In the config, profile_dir " \
                       'under [thunderbird] names the one you use.')
      end

      # @param folder [String] the config's documents folder
      # @return [void]
      def documents(folder)
        locations = SearchLocations.new(env: @env)
        unless locations.covers?(folder)
          unless @terminal.ask?("GNOME's file index leaves out #{tilde(folder)}, your documents folder, so Puri " \
                                "can't search it. Add it to the index's Search Locations?")
            return @terminal.todo("GNOME's file index leaves out #{tilde(folder)}, so Puri can't search it: in " \
                                  "GNOME's Settings, Search → Search Locations, add it.")
          end
          locations.add(folder)
          return @terminal.note("Added #{tilde(folder)} to GNOME's Search Locations. The index takes a while to read " \
                                'it: run bin/setup again later to check.')
        end
        index_text(FileIndex.new, folder)
      rescue GSettings::Error => e
        @terminal.todo("Can't tell which folders GNOME's file index reads: #{e.message}")
      end

      # @param index [Puri::Setup::FileIndex]
      # @param folder [String]
      # @return [void]
      def index_text(index, folder)
        if (reason = index.unavailable_reason(folder))
          return @terminal.todo("Puri can't search #{tilde(folder)} yet: #{reason}")
        end
        unless index.idle?
          return @terminal.note("GNOME's file index is still reading your files, so Puri may miss the newest. Run " \
                                "bin/setup again once `localsearch status` says it's idle.")
        end
        return @terminal.done("Your documents, #{tilde(folder)}, in GNOME's file index") unless
          (file = index.office_without_text(folder))

        unless @terminal.ask?("Your office files, such as #{tilde(file)}, are in GNOME's file index without their " \
                              "text, so Puri finds them only by name. Have the index read #{tilde(folder)} anew? " \
                              'That takes it a while.')
          return @terminal.todo("Your office files are in GNOME's file index without their text: localsearch reset " \
                                "--file #{tilde(folder)} has it read them anew.")
        end
        if index.reindex(folder)
          @terminal.note("GNOME's file index is reading #{tilde(folder)} anew: run bin/setup again later to check.")
        else
          @terminal.todo("localsearch reset --file #{tilde(folder)} failed: localsearch status may say why.")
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
