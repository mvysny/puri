# frozen_string_literal: true

module Puri
  module Setup
    # What Puri needs, by what the config turns on, each a {Check}:
    #
    #   checks = Checks.new(Core::Config.load)
    #   checks.groups                       # => [:models, :dictation, :converter, :mail, :documents]
    #   checks.groups.flat_map { checks.run(_1) }.map(&:text)
    #   # => ["The model, ggml-org/Qwen3.5-4B-GGUF:Q4_K_M, on http://127.0.0.1:8080",
    #   #     "whisper-cli, /usr/bin/whisper-cli, which dictation runs on",
    #   #     "Dictation's model, ggerganov/whisper.cpp:ggml-small.bin, isn't downloaded.",
    #   #     "podman, /usr/bin/podman, which reads the office files GNOME's file index doesn't hold",
    #   #     "Thunderbird's global search is off, so Puri finds no mail: in Thunderbird, …",
    #   #     "Your documents, ~/Documents, in GNOME's file index"]
    #
    # Each server is asked for the models the config names on it ({ModelServer}), and dictation's
    # model is looked for where Puri runs it ({Whisper}, {HubDownload}); Thunderbird ({Calendars}) and
    # the documents ({SearchLocations}, {FileIndex}), and what reads an office file from either
    # ({Converter}), are checked where the config turns them on. A group takes seconds when its
    # server doesn't answer, and does nothing but look: Hugging Face is
    # asked only once the user has a model downloaded, by the {Check#fix}.
    class Checks
      # @return [String] the web page, whose `server.html` the advice links to
      SITE = 'https://puri-ai.de'

      # @return [Array<Symbol>] what {#run} takes, in the order to show them
      attr_reader :groups

      # @param config [Puri::Core::Config]
      # @param env [#[]] where the XDG folders, `HOME`, `PATH`, the hub cache's and `HF_ENDPOINT` come
      #   from
      # @param sandboxed [Boolean] whether Puri runs as a Flatpak
      def initialize(config, env: ENV, sandboxed: Puri.flatpak?)
        @config = config
        @env = env
        @sandboxed = sandboxed
        @groups = [
          :models,
          (:dictation if config.dictation && !config.dictation.url),
          (:converter if config.thunderbird || config.documents),
          (:mail if config.thunderbird),
          (:documents if config.documents)
        ].compact.freeze
      end

      # @param group [Symbol] one of {#groups}
      # @return [Array<Puri::Setup::Check>]
      def run(group)
        raise ArgumentError, "no group #{group.inspect}" unless @groups.include?(group)

        send(group)
      end

      private

      # @return [Array<Puri::Setup::Check>]
      def models
        @config.servers.flat_map do |server|
          llms = @config.llms.select { [_1.server, _1.api_key] == [server.url, server.api_key] }
          asked = ModelServer.new(server.url, api_key: server.api_key)
          llms.map(&:model).uniq.map { |name| model(asked, server.url, name, "server:#{server.id}") }
        rescue ModelServer::Error => e
          [Check.todo("Puri can't ask the model's server, #{server.url}, for its models: #{e.message}. " \
                      "#{SITE}/server.html says how to run one, and where its key goes.",
                      id: "server:#{server.id}", about: "server:#{server.id}")]
        end
      end

      # @param server [Puri::Setup::ModelServer]
      # @param url [String] its
      # @param model [String]
      # @param about [String]
      # @return [Puri::Setup::Check]
      # @raise [Puri::Setup::ModelServer::Error]
      def model(server, url, model, about)
        at = { id: "#{about} #{model}", about: }
        if (other = server.instead_of(model))
          return Check.note("The model's server, #{url}, runs only #{other}, and answers with it, not with " \
                            "#{model}, which Puri's settings name. Change one to match the other: " \
                            "#{SITE}/models.html says how.", **at)
        end
        return Check.done("The model, #{model}, on #{url}", **at) if server.serves?(model)

        others = server.models
        only = ", only #{some(others)}" unless others.empty?
        Check.todo("The model's server, #{url}, has no #{model}#{only}; Puri's settings name it.", **at)
      end

      # @param names [Array<String>]
      # @return [String] the first few, and how many more
      def some(names) = names.size > 4 ? "#{names.first(3).join(', ')} and #{names.size - 3} more" : names.join(', ')

      # @return [Array<Puri::Setup::Check>]
      def dictation = [Whisper.new(env: @env).check, dictation_model(@config.dictation.model)]

      # @param model [String] `org/repo:file`
      # @return [Puri::Setup::Check]
      def dictation_model(model)
        at = { id: 'dictation', about: 'dictation' }
        cache = Core::HubCache.new(env: @env)
        return Check.done("Dictation's model, #{model}", **at) if cache.file(model)

        Check.todo("Dictation's model, #{model}, isn't downloaded.", action: 'Download it from Hugging Face',
                                                                     **at) do |progress|
          hub = HubDownload.new(cache, env: @env)
          plan = hub.file(model)
          progress.call(plan.fetched, plan.size)
          hub.fetch(plan) { |fetched| progress.call(fetched, plan.size) }
          Check.done("Dictation's model, #{model}, downloaded", **at)
        rescue HubDownload::Error => e
          Check.todo("Dictation's model, #{model}, didn't download: #{e.message}", **at)
        end
      end

      # @return [Array<Puri::Setup::Check>]
      def converter = [Converter.new(env: @env, sandboxed: @sandboxed).check]

      # @return [Array<Puri::Setup::Check>]
      def mail
        at = { id: 'mail', about: 'mail' }
        profile = Pikuri::Thunderbird::Profile.discover(profile_dir: @config.thunderbird.profile_dir)
        unless profile&.mail_account?
          return [Check.note('Thunderbird has no mail account here, so Puri reads no mail, contacts or calendar. ' \
                             "Add yours in Thunderbird; or, to go without, turn mail off in Puri's Settings.", **at)]
        end

        [mail_index(profile, at), *Calendars.uncached(profile.prefs_path).map do |name|
          Check.todo("The calendar “#{name}” keeps no copy on your disk, so Puri can't read it: in Thunderbird, " \
                     'right-click it, then Properties → Offline Support.', id: "calendar:#{name}", about: 'mail')
        end]
      rescue Pikuri::Thunderbird::Profile::DiscoveryError => e
        [Check.todo("Puri can't tell which Thunderbird profile to read: #{e.message} Puri's Settings, under Mail, " \
                    'take the one you use.', **at)]
      end

      # @param profile [Pikuri::Thunderbird::Profile]
      # @param at [Hash{Symbol => String}] the check's `id:` and `about:`
      # @return [Puri::Setup::Check]
      def mail_index(profile, at)
        if !profile.gloda_indexing?
          Check.todo("Thunderbird's global search is off, so Puri finds no mail: in Thunderbird, Settings → " \
                     'General → Enable Global Search and Indexer.', **at)
        elsif !profile.gloda?
          Check.note("Thunderbird hasn't indexed your mail yet, so Puri finds none: leave Thunderbird open a while.",
                     **at)
        else
          Check.done("Thunderbird's mail index, in #{tilde(profile.dir)}", **at)
        end
      end

      # A Flatpak can't read or change the Search Locations, which are the host's settings, so there
      # the index itself is asked, and its answer names GNOME's Settings.
      #
      # @return [Array<Puri::Setup::Check>]
      def documents
        at = { id: 'documents', about: 'documents' }
        folder = @config.documents.folder
        locations = SearchLocations.new(env: @env)
        return [indexed(FileIndex.new, folder)] if @sandboxed || locations.covers?(folder)

        [Check.todo("GNOME's file index leaves out #{tilde(folder)}, your documents folder, so Puri can't search it.",
                    action: "Add it to the index's Search Locations", **at) do
          locations.add(folder)
          Check.note("Added #{tilde(folder)} to GNOME's Search Locations. The index takes a while to read it.", **at)
        rescue GSettings::Error => e
          Check.todo("GNOME didn't take #{tilde(folder)} into its Search Locations: #{e.message}", **at)
        end]
      rescue GSettings::Error => e
        [Check.todo("Can't tell which folders GNOME's file index reads: #{e.message}", **at)]
      end

      # In a Flatpak only whether a search there finds anything: the rest takes the `localsearch`
      # command, which the sandbox lacks.
      #
      # @param index [Puri::Setup::FileIndex]
      # @param folder [String]
      # @return [Puri::Setup::Check]
      def indexed(index, folder)
        at = { id: 'documents', about: 'documents' }
        found = Check.done("Your documents, #{tilde(folder)}, in GNOME's file index", **at)
        if (reason = index.unavailable_reason(folder))
          return Check.todo("Puri can't search #{tilde(folder)} yet: #{reason}", **at)
        end
        return found if @sandboxed

        unless index.idle?
          return Check.note("GNOME's file index is still reading your files, so Puri may miss the newest.", **at)
        end

        file = index.office_without_text(folder)
        return found unless file

        Check.todo("Your office files, such as #{tilde(file)}, are in GNOME's file index without their text, so " \
                   'Puri finds them only by name.', action: 'Have the index read them anew, which takes a while',
                                                    **at) do
          if index.reindex(folder)
            Check.note("GNOME's file index is reading #{tilde(folder)} anew.", **at)
          else
            Check.todo("localsearch reset --file #{tilde(folder)} failed: localsearch status may say why.", **at)
          end
        end
      rescue Pikuri::Fileindex::LocalSearch::CommandError => e
        Check.todo("Puri can't read #{tilde(folder)} in GNOME's file index: #{e.message}", **at)
      end

      # @param path [String]
      # @return [String]
      def tilde(path) = Terminal.tilde(path)
    end
  end
end
