# frozen_string_literal: true

module Puri
  module Setup
    # What Puri needs, by what the config turns on, each a {Check}:
    #
    #   checks = Checks.new(Core::Config.load)
    #   checks.groups                       # => [:models, :dictation, :mail, :documents]
    #   checks.groups.flat_map { checks.run(_1) }.map(&:text)
    #   # => ["The model, unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS, on http://127.0.0.1:8080",
    #   #     "Dictation, on http://127.0.0.1:8081",
    #   #     "Thunderbird's global search is off, so Puri finds no mail: in Thunderbird, …",
    #   #     "Your documents, ~/Documents, in GNOME's file index"]
    #
    # Each server is asked for the models the config names on it ({ModelServer}); dictation's server
    # ({TranscriptionServer}), Thunderbird, and the documents ({SearchLocations}, {FileIndex}) are checked
    # where the config turns them on. In a Flatpak the key that opens Puri ({GlobalShortcut}) comes first.
    # A group takes seconds when its server doesn't answer, and does nothing but look.
    class Checks
      # @return [String] the web page, whose `server.html` and `dictation.html` the advice links to
      SITE = 'https://puri-ai.de'

      # @return [String] where Thunderbird has its global search, in the words of its settings since 162
      SEARCH_SETTING = 'Settings → General → Turn on search across all email accounts'

      # @return [Array<Symbol>] what {#run} takes, in the order to show them
      attr_reader :groups

      # @param config [Puri::Core::Config]
      # @param env [#[]] where the XDG folders, `HOME` and `PATH` come from
      # @param sandboxed [Boolean] whether Puri runs as a Flatpak
      # @param shortcut [Puri::Setup::GlobalShortcut, nil] the running Puri's; nil where {Install} binds the key
      def initialize(config, env: ENV, sandboxed: Puri.flatpak?, shortcut: nil)
        @config = config
        @shortcut = shortcut
        @env = env
        @sandboxed = sandboxed
        @groups = [
          (:shortcut if shortcut),
          :models,
          (:dictation if config.dictation),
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
      def shortcut = [opening(@shortcut.found)]

      # @param found [Puri::Setup::GlobalShortcut::Found]
      # @return [Puri::Setup::Check]
      def opening(found)
        at = { id: 'shortcut', about: 'shortcut' }
        page = "GNOME's Settings, under Apps → Puri"
        case found.state
        when :bound
          if found.at_login
            return Check.done("#{found.keys} opens Puri. Change it in #{page}; keep Autostart on there, or the key " \
                              'works only once you have opened Puri.', **at)
          end

          Check.note("#{found.keys} opens Puri, but only while it runs, and GNOME doesn't let it start at login: " \
                     "allow it to run in the background in #{page}.", **at)
        when :off
          Check.note("No key opens Puri, as its shortcut has none: give it one in #{page}.", **at)
        when :unavailable
          Check.note("This desktop binds no key for Puri (#{found.reason}), which takes GNOME 48 or later. You " \
                     "can do it in GNOME's Settings, under Keyboard → Custom Shortcuts, with this command:\n" \
                     "gapplication launch #{Install::APP_ID}", **at)
        else
          Check.todo('No key opens Puri yet. GNOME asks you to confirm it, and Puri then starts at login, hidden, ' \
                     'so that the key works.', action: 'Use Super+Alt+Space', **at) do
            opening(@shortcut.choose)
          end
        end
      end

      # @return [Array<Puri::Setup::Check>]
      def models
        @config.servers.flat_map do |server|
          llms = @config.llms.select { [_1.server, _1.api_key] == [server.url, server.api_key] }
          asked = ModelServer.new(server.url, api_key: server.api_key)
          llms.map(&:model).uniq.map { |name| model(asked, server.url, name, "server:#{server.id}") }
        rescue HttpServer::Error => e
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
      # @raise [Puri::Setup::HttpServer::Error]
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
      def dictation
        at = { id: 'dictation', about: 'dictation' }
        table = @config.dictation
        TranscriptionServer.new(table.url, api_key: table.api_key).try(table.model)
        [Check.done("Dictation, on #{table.url}", **at)]
      rescue HttpServer::Error => e
        [Check.todo("Puri can't dictate on #{table.url}: #{e.message}. #{SITE}/dictation.html says how to run " \
                    "Whisper there; or, to go without, turn the mic off in Puri's Settings.", **at)]
      end

      # @return [Array<Puri::Setup::Check>]
      def mail
        at = { id: 'mail', about: 'mail' }
        profile = ThunderbirdDesktop::Profile.discover(profile_dir: @config.thunderbird.profile_dir)
        unless profile&.mail_account?
          return [Check.note("#{no_account} Or, to go without, turn mail off in Puri's Settings.", **at)]
        end

        [mail_index(profile, at), *calendars(profile)]
      rescue ThunderbirdDesktop::ProfileError => e
        [Check.todo("Puri can't tell which Thunderbird profile to read: #{outside(e.message)} Puri's Settings, " \
                    'under Mail, take the one you use.', **at)]
      end

      # A Flatpak sees a Thunderbird folder only if it was there when Puri started, and Flathub's
      # Thunderbird never, as the manifest doesn't mount that one's. A restart from Puri's Settings
      # stays in the same sandbox, so it takes a quit.
      #
      # @return [String] that Puri finds no mail account, and what to do about it
      def no_account
        unless @sandboxed
          return 'Thunderbird has no mail account here, so Puri reads no mail, contacts or calendar. ' \
                 'Add yours in Thunderbird.'
        end

        'Puri finds no mail account in Thunderbird, so it reads no mail, contacts or calendar. Add yours in ' \
          "Thunderbird, then quit Puri with Ctrl+Q and open it again. Puri can't read Flathub's Thunderbird yet, " \
          "only your distro's own."
      end

      # Fedora's Thunderbird has its global search off by default, which its files don't tell, but for an
      # index that stays empty.
      #
      # @param profile [ThunderbirdDesktop::Profile]
      # @param at [Hash{Symbol => String}] the check's `id:` and `about:`
      # @return [Puri::Setup::Check]
      def mail_index(profile, at)
        if !profile.gloda_indexing?
          Check.todo("Thunderbird's global search is off, so Puri finds no mail: in Thunderbird, #{SEARCH_SETTING}.",
                     **at)
        elsif !profile.gloda? || empty_index?(profile)
          Check.todo("Thunderbird's mail index is empty, so Puri finds no mail: in Thunderbird, #{SEARCH_SETTING}, " \
                     'which is off at first on Fedora. If it is on, leave Thunderbird open a while.', **at)
        else
          Check.done("Thunderbird's mail index, in #{tilde(outside(profile.dir))}", **at)
        end
      rescue ThunderbirdDesktop::Busy
        Check.note("Thunderbird is busy writing its mail index, so Puri can't tell yet whether your mail is in it.",
                   **at)
      rescue ThunderbirdDesktop::Error => e
        Check.todo("Puri finds no mail: #{e.message}", **at)
      end

      # Counts the mail rather than search it, which would index the text of every mail first.
      #
      # @param profile [ThunderbirdDesktop::Profile] one with an index
      # @return [Boolean]
      # @raise [ThunderbirdDesktop::Busy] when Thunderbird keeps writing to it
      # @raise [ThunderbirdDesktop::Error] when it can't be read, as a later Thunderbird's might not
      def empty_index?(profile) = read(profile) { _1.mail.stats.messages.zero? }

      # The calendars Puri can't read; nothing when it reads them all. One the user switched off
      # themselves is left out.
      #
      # @param profile [ThunderbirdDesktop::Profile]
      # @return [Array<Puri::Setup::Check>]
      def calendars(profile)
        read(profile) { _1.calendar.unsearched_calendars }.map do |calendar|
          Check.todo(unread(calendar), id: "calendar:#{calendar.reason}:#{calendar.name}", about: 'mail')
        end
      rescue ThunderbirdDesktop::Busy
        [Check.note("Thunderbird is busy writing its calendars, so Puri can't tell yet whether it can read them all.",
                    id: 'calendars', about: 'mail')]
      rescue ThunderbirdDesktop::Error => e
        [Check.todo("Puri finds no events: #{e.message}", id: 'calendars', about: 'mail')]
      end

      # @param calendar [ThunderbirdDesktop::Calendar::Unsearched]
      # @return [String] why Puri can't read it, and what to do about it
      def unread(calendar)
        case calendar.reason
        when :not_stored
          "The calendar “#{calendar.name}” keeps no copy on your disk, so Puri can't read it: in Thunderbird, " \
          'right-click it, then Properties → Offline Support.'
        when :switched_off
          "Thunderbird switched the calendar “#{calendar.name}” off by itself, after a failed login for example, so " \
          "Puri can't read it: in Thunderbird, right-click it, then Properties, and switch it on. If it has no " \
          'switch there, install or enable its add-on again.'
        else raise ArgumentError, "no advice for #{calendar.reason.inspect}"
        end
      end

      # @param profile [ThunderbirdDesktop::Profile]
      # @yieldparam reader [ThunderbirdDesktop::Reader] on copies of its databases, gone afterwards
      # @yieldreturn [Object]
      # @return [Object] the block's
      def read(profile)
        cache = Core::PikuriCore.cache_dir(env: @env)
        FileUtils.mkdir_p(cache, mode: 0o700)
        Dir.mktmpdir('check-', cache) do |dir|
          reader = ThunderbirdDesktop.open(profile:, cache_dir: dir)
          yield reader
        ensure
          reader&.close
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

      # Flatpak shows a Thunderbird folder of `~/.config` in the sandbox's own config folder too, and only there
      # is it looked for (`R_flatpak_thunderbird`). The user knows the first, which the settings take as well.
      #
      # @param text [String] a path, or words with one in them
      # @return [String] with that folder named as it is outside the sandbox
      def outside(text)
        inside = @env['XDG_CONFIG_HOME'].to_s
        return text if !@sandboxed || inside.empty?

        config = @env['HOST_XDG_CONFIG_HOME'].to_s
        config = File.join(Dir.home, '.config') if config.empty?
        text.gsub(File.join(inside, 'thunderbird'), File.join(config, 'thunderbird'))
      end

      # @param path [String]
      # @return [String] with the home folder as `~`
      def tilde(path)
        home = Dir.home
        path == home || path.start_with?("#{home}/") ? "~#{path.delete_prefix(home)}" : path
      end
    end
  end
end
