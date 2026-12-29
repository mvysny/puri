# frozen_string_literal: true

require 'json'
require 'shellwords'
require 'typemap'

module Puri
  module Core
    # Puri's `config.json`: the model servers and the models on them, the search engines' keys, the
    # Thunderbird profile and the documents folder. Loaded once at startup, and required: there is
    # no built-in connection, so a missing or incomplete file raises {Error} pointing at {EXAMPLE},
    # and Puri does not start.
    #
    #   config = Config.load
    #   config.primary_llm   # => Llm(name:, server:, model:, api_key:, context_window:, params:, thinking:)
    #   config.titler_llm    # => the same with its thinking off
    #   config.servers       # => [Server(id:, url:, api_key:, max_concurrent_requests:)]
    #   config.search        # => SearchTable(brave_key:, exa_key:, engines:), or nil with no key
    #   config.thunderbird   # => ThunderbirdTable(enabled:, profile_dir:), or nil when switched off
    #   config.documents     # => Documents(folder:), or nil without the entry
    #   config.maps          # => MapsTable(tiles:), or nil without the entry
    #   config.weather       # => WeatherTable(url:), or nil without the entry
    #   config.dictation     # => DictationTable(url:, api_key:, model:, language:), or nil without the entry
    #
    # The file is Puri's own, `$XDG_CONFIG_HOME/puri/config.json` (default `~/.config`), one file
    # with no layer under it (`D_own_config`); a key it doesn't know is an error. All it can hold,
    # though JSON itself takes no comments:
    #
    #   {
    #     "servers": [{                       // each box: its URL and key, stated once
    #       "id": "s1",                       // what the models call it; never shown
    #       "url": "http://127.0.0.1:8080",   // required; Puri runs no model server (`D_model_server`)
    #       "api_key": "…",                   // optional, for a server that asks for one
    #       "max_concurrent_requests": 1      // optional; omitted, sized from the server's slots
    #     }],
    #     "models": [{                        // the first is the default, and writes the titles
    #       "server": "s1",                   // a server's id, never a URL
    #       "model": "ggml-org/Qwen3.5-4B-GGUF:Q4_K_M",
    #       "thinking": true,                 // optional, the default; sent either way
    #       "context_window": 65536,          // optional; omitted, pikuri asks the server
    #       "params": { … }                   // optional; merged into every request, verbatim
    #     }],
    #     "search": {                         // optional; without a key, the agent has no web tools
    #       "brave_key": "…",                 // Brave's, Exa's or both: only they return page text
    #       "exa_key": "…",
    #       "engines": ["brave"]              // optional; omitted, every engine with a key
    #     },
    #     "thunderbird": {                    // optional; omitted, the profile is discovered
    #       "enabled": false,                 // optional; false, the agent has no mail or calendar
    #       "profile_dir": "~/.thunderbird/x" // optional; omitted, discovered (snap, then apt)
    #     },
    #     "documents": {                      // optional; omitted, the agent has no files
    #       "folder": "~/Documents"           // optional; omitted, the desktop's own, in its language
    #     },
    #     "maps": {                           // optional; omitted, the agent has no place tools
    #       "tiles": "https://tile.openstreetmap.org/{z}/{x}/{y}.png"   // required; the map's tiles
    #     },
    #     "weather": {                        // optional, and only with maps; omitted, no weather tool
    #       "url": "https://api.open-meteo.com"   // optional, the default; a self-hosted Open-Meteo
    #     },
    #     "dictation": {                      // optional; omitted, the prompt has no mic
    #       "url": "http://127.0.0.1:8081",   // optional; an OpenAI-style transcription server, and
    #                                         // without it Puri runs whisper-cli once per clip
    #       "api_key": "…",                   // optional, and only with a url
    #       "model": "whisper-1",             // with a url, optional, the default, which whisper-server
    #                                         // ignores; without, required: the file whisper-cli loads,
    #                                         // "ggerganov/whisper.cpp:ggml-small.bin"
    #       "language": "auto"                // optional, the default; or a code such as "de"
    #     }
    #   }
    #
    # == Implementation details
    #
    # Typemap maps the parsed JSON onto {Root} and the classes in it, checking each value against
    # the type its YARD tag gives, read back from `sig/puri.rbs`: a stale `sig/` means stale
    # config types, so `rake sig` after changing a tag. {.from_h} then resolves each {ModelTable}
    # against its {Server} into an {Llm}.
    #
    # Immutable.
    class Config
      # Raised for a missing, unreadable, malformed or incomplete config; the message names the
      # file or the offending key, and says what to write.
      class Error < StandardError; end

      # One inference server, referenced by {#id} from any number of `models`.
      #
      # @!attribute [r] id
      #   @return [String] what a model's `server` names; never shown, never stored
      # @!attribute [r] url
      #   @return [String, nil] base URL, with or without `/v1`; pikuri strips it either way. Never
      #     nil once loaded: {Config.from_h} rejects a server without one, saying how to run one.
      # @!attribute [r] api_key
      #   @return [String, nil] the key, stored literally, or nil for a server that needs none.
      #     In this file rather than an env var, which every subprocess would inherit.
      # @!attribute [r] max_concurrent_requests
      #   @return [Integer, nil] a `Pikuri::Conversations::Throttle` limit, or nil to size it from
      #     the server's own `total_slots`
      class Server < Data.define(:id, :url, :api_key, :max_concurrent_requests)
        extend Typemap::Constrain

        constrain :id, :url, not_blank: true
        constrain :max_concurrent_requests, in: (1..)

        # @param id [String]
        # @param url [String, nil]
        # @param api_key [String, nil]
        # @param max_concurrent_requests [Integer, nil]
        def initialize(id:, url: nil, api_key: nil, max_concurrent_requests: nil) = super

        # Names the entry in a schema error: `servers[1] "s1".url: required`.
        #
        # @param raw [Hash{String => Object}] the entry as written, unchecked
        # @return [Object] its `id`
        def self.entry_name(raw) = raw['id']
      end

      # One model connection, its {Server} resolved into it.
      #
      # @!attribute [r] name
      #   @return [String] unique, and what the model menu shows, e.g. `"Ornith-1.5, no thinking"`
      # @!attribute [r] server
      #   @return [String] the {Server#url}, never the id the file wrote
      # @!attribute [r] model
      #   @return [String] the model id sent to the server
      # @!attribute [r] api_key
      #   @return [String, nil] the {Server#api_key}
      # @!attribute [r] context_window
      #   @return [Integer, nil] the stated cap, or nil to let pikuri ask the server
      # @!attribute [r] params
      #   @return [Hash{String => Object}] merged into every request on this connection, e.g.
      #     `{"temperature" => 0.6}`; frozen, `{}` when omitted
      # @!attribute [r] thinking
      #   @return [Boolean] sent as the chat template's `enable_thinking`, true or false: a model's
      #     own default differs per model
      class Llm < Data.define(:name, :server, :model, :api_key, :context_window, :params, :thinking)
        # @return [String] the request parameter that holds the chat template's arguments
        TEMPLATE = 'chat_template_kwargs'

        # @param name [String]
        # @param server [String]
        # @param model [String]
        # @param api_key [String, nil]
        # @param context_window [Integer, nil]
        # @param params [Hash{String => Object}]
        # @param thinking [Boolean]
        def initialize(name:, server:, model:, api_key: nil, context_window: nil, params: {}, thinking: true)
          super(name:, server:, model:, api_key:, context_window:, params: params.freeze, thinking:)
        end

        # The connection an agent rides; `params` go with it, so a connection stays
        # non-thinking wherever its transport goes. No `with_detected_modalities`: Puri sends no
        # attachments, so probing the model's modalities would buy two requests at startup for
        # nothing.
        #
        #   Pikuri::Agent.new(transport: config.primary_llm.transport, system_prompt:)
        #
        # @return [Pikuri::Agent::ChatTransport]
        def transport
          template = { **params.fetch(TEMPLATE, {}), 'enable_thinking' => thinking }
          Pikuri::Agent::ChatTransport.from_openai_server(server:, model:, api_key: api_key || 'not-needed',
                                                          context_window:, params: { **params, TEMPLATE => template })
        end
      end

      # One of `models` as the file writes it; {Config.from_h} resolves it into an {Llm}.
      #
      # @!attribute [r] server
      #   @return [String] the {Server#id} it runs on
      # @!attribute [r] model
      #   @return [String] see {Llm#model}
      # @!attribute [r] thinking
      #   @return [Boolean] see {Llm#thinking}
      # @!attribute [r] context_window
      #   @return [Integer, nil] see {Llm#context_window}
      # @!attribute [r] params
      #   @return [Hash{String => Object}] see {Llm#params}; checked to be an object, its contents
      #     the server's business
      class ModelTable < Data.define(:server, :model, :thinking, :context_window, :params)
        extend Typemap::Constrain

        constrain :server, :model, not_blank: true
        constrain :context_window, in: (1..)

        # @param server [String]
        # @param model [String]
        # @param thinking [Boolean]
        # @param context_window [Integer, nil]
        # @param params [Hash{String => Object}]
        def initialize(server:, model:, thinking: true, context_window: nil, params: {}) = super

        # @param raw [Hash{String => Object}] see {Server.entry_name}
        # @return [Object] its `model`
        def self.entry_name(raw) = raw['model']
      end

      # The `search` entry: the keys `Pikuri::Web::Search.build` takes, and its engines. Only
      # Brave and Exa: `web_read_cached` reads the page text an engine returns with its results,
      # and DuckDuckGo returns none (`D_search_engines`).
      #
      # @!attribute [r] brave_key
      #   @return [String, nil] a Brave Search API key, https://api-dashboard.search.brave.com
      # @!attribute [r] exa_key
      #   @return [String, nil] an Exa key, https://exa.ai
      # @!attribute [r] engines
      #   @return [Array<String>, nil] `brave`, `exa` or both, each with its key; a set, since
      #     pikuri shuffles them per query. Nil for every engine with a key.
      class SearchTable < Data.define(:brave_key, :exa_key, :engines)
        # @param brave_key [String, nil]
        # @param exa_key [String, nil]
        # @param engines [Array<String>, nil]
        def initialize(brave_key: nil, exa_key: nil, engines: nil) = super

        # @return [Boolean] whether a key is set, Brave's or Exa's
        def keyed? = [brave_key, exa_key].any? { !_1.to_s.strip.empty? }
      end

      # The `thunderbird` entry: which local profile `Pikuri::Thunderbird::Extension` reads.
      #
      # @!attribute [r] enabled
      #   @return [Boolean] false leaves the agent without mail, contacts and calendar
      # @!attribute [r] profile_dir
      #   @return [String, nil] the profile directory, `~` expanded; nil to discover it, which
      #     fails, naming both, when two installs hold a mail account
      class ThunderbirdTable < Data.define(:enabled, :profile_dir)
        extend Typemap::Constrain

        constrain :profile_dir, not_blank: true

        # @param enabled [Boolean]
        # @param profile_dir [String, nil]
        def initialize(enabled: true, profile_dir: nil) = super
      end

      # The `documents` entry as the file writes it; {Config.from_h} resolves it into a
      # {Documents}.
      #
      # @!attribute [r] folder
      #   @return [String, nil] see {Documents#folder}, `~` unexpanded; nil for the desktop's own
      #     Documents folder
      class DocumentsTable < Data.define(:folder)
        extend Typemap::Constrain

        constrain :folder, not_blank: true

        # @param folder [String, nil]
        def initialize(folder: nil) = super
      end

      # The `maps` entry, which turns on `place_search`, `route` and the map under an answer.
      # Their services are fixed, OSM's own; the tiles are a setting, as OSM's terms ask an app not
      # to hard-code its tile server.
      #
      # @!attribute [r] tiles
      #   @return [String] the tile server's URL template, with `{z}`, `{x}` and `{y}` in it
      class MapsTable < Data.define(:tiles)
        extend Typemap::Constrain

        constrain :tiles, not_blank: true
      end

      # The `weather` entry, which turns on the `weather` tool (`D_weather`). It finds its place
      # through the place tools, so it needs `maps` too. The forecast is Open-Meteo's, whose server
      # is open source, so the URL is a setting.
      #
      # @!attribute [r] url
      #   @return [String] the API's base, without `/v1`
      class WeatherTable < Data.define(:url)
        extend Typemap::Constrain

        constrain :url, not_blank: true

        # @param url [String]
        def initialize(url: Weather::OpenMeteo::URL) = super
      end

      # The `dictation` entry, which turns on the mic in the prompt (`D_dictation`): with a
      # `url`, an OpenAI-style transcription server of the user's own, whisper.cpp's
      # `whisper-server` unless they opt into a hosted one; without, `whisper-cli` on this
      # machine, run once per clip (`D_model_server`). Its own URL, not one of `servers`: those are
      # chat servers.
      #
      # @!attribute [r] url
      #   @return [String, nil] base URL, with or without `/v1`; nil for `whisper-cli`
      # @!attribute [r] api_key
      #   @return [String, nil] the key, or nil for a server that needs none
      # @!attribute [r] model
      #   @return [String, nil] with a `url`, what the request names, which `whisper-server`
      #     ignores; without, the file `whisper-cli` loads, `org/repo:file` in the {HubCache}.
      #     Nil only as the file writes it: {Config.from_h} fills in `whisper-1` for a server.
      # @!attribute [r] language
      #   @return [String] what is spoken, a code such as `de`, or {AUTO}
      class DictationTable < Data.define(:url, :api_key, :model, :language)
        extend Typemap::Constrain

        # Whisper detects the language: `whisper-cli` at the price of a second encoder pass,
        # 4.6 s more for a clip on a CPU (`R_whisper_cli`); a server is left its own `-l`.
        #
        # @return [String]
        AUTO = 'auto'

        constrain :url, :model, :language, not_blank: true

        # @param url [String, nil]
        # @param api_key [String, nil]
        # @param model [String, nil]
        # @param language [String]
        def initialize(url: nil, api_key: nil, model: nil, language: AUTO) = super
      end

      # The folder the agent searches and reads, and writes only in its {#notes}. Search goes
      # through the desktop's own file index, bounded to this folder.
      #
      # @!attribute [r] folder
      #   @return [String] an existing directory, absolute
      class Documents < Data.define(:folder)
        # @return [String] where the agent writes, and keeps its memory
        def notes = File.join(folder, 'Notes')

        # @return [String] the memory note, read into each agent's system prompt
        def memory = File.join(notes, 'PURI.md')
      end

      # The whole file. Every key defaults to empty, so {Config.from_h} rather than Typemap says
      # what is missing, with the example to paste.
      #
      # @!attribute [r] servers
      #   @return [Array<Server>] ids unique
      # @!attribute [r] models
      #   @return [Array<ModelTable>] the first the default
      # @!attribute [r] search
      #   @return [SearchTable, nil] the `search` entry
      # @!attribute [r] thunderbird
      #   @return [ThunderbirdTable, nil] the `thunderbird` entry
      # @!attribute [r] documents
      #   @return [DocumentsTable, nil] the `documents` entry
      # @!attribute [r] maps
      #   @return [MapsTable, nil] the `maps` entry
      # @!attribute [r] weather
      #   @return [WeatherTable, nil] the `weather` entry
      # @!attribute [r] dictation
      #   @return [DictationTable, nil] the `dictation` entry
      class Root < Data.define(:servers, :models, :search, :thunderbird, :documents, :maps, :weather, :dictation)
        extend Typemap::Constrain

        constrain :servers, unique_by: :id

        # @param servers [Array<Server>]
        # @param models [Array<ModelTable>]
        # @param search [SearchTable, nil]
        # @param thunderbird [ThunderbirdTable, nil]
        # @param documents [DocumentsTable, nil]
        # @param maps [MapsTable, nil]
        # @param weather [WeatherTable, nil]
        # @param dictation [DictationTable, nil]
        def initialize(servers: [], models: [], search: nil, thunderbird: nil, documents: nil, maps: nil,
                       weather: nil, dictation: nil) = super
      end

      # The `config.json` the install guide has the user copy, every feature on but web search; the
      # "nothing configured" errors point at it. A path into this checkout, which Puri always runs
      # from.
      #
      # @return [String]
      EXAMPLE = File.expand_path('../../../docs/config.json', __dir__)

      # The file's name, and its directory under the XDG config root.
      #
      # @return [String]
      FILENAME = 'config.json'
      # @return [String]
      XDG_SUBDIR = 'puri'

      # Types come from sig/ (the YARD tags, through sord), so each is written once.
      #
      # @return [Typemap::Mapper]
      MAPPER = Typemap::Mapper.new(types: Typemap::Mapper::RBSTypes.new)
      private_constant :MAPPER

      # Reads and resolves the user's file.
      #
      # @param env [#[]] where `XDG_CONFIG_HOME` and `HOME` come from; specs pass their own
      # @return [Puri::Core::Config]
      # @raise [Error] when there is no file, it can't be read or parsed, or {.from_h} refuses it
      def self.load(env: ENV)
        raise Error, "no config file found. #{copy_example(env)}" unless exists?(env:)

        path = user_path(env:)
        parsed = parse_file(path)
        warn_loose_perms(path, parsed)
        from_h(parsed, env:)
      end

      # Checks and resolves a configuration that isn't, or not yet, the user's file.
      #
      #   Config.from_h(JSON.parse(File.read(Config.user_path)).except('search'))
      #
      # @param raw [Hash{String => Object}] what the file would hold, parsed
      # @param env [#[]] see {.load}
      # @return [Puri::Core::Config]
      # @raise [Error] when a value breaks the schema, `models` is empty, names an unknown server or
      #   the same model twice, a server has no `url`, `search` names an engine it can't use, or
      #   `weather` comes without `maps`
      def self.from_h(raw, env: ENV)
        root = map(raw)
        raise Error, "no model is defined under \"models\"; #{EXAMPLE} has one" if root.models.empty?

        root.servers.each { check_url(_1) }
        new(llms: resolve_models(root.models, root.servers.to_h { [_1.id, _1] }), servers: root.servers,
            search: resolve_search(root.search), thunderbird: resolve_thunderbird(root.thunderbird),
            documents: root.documents && resolve_documents(root.documents, env),
            maps: root.maps && resolve_maps(root.maps),
            weather: root.weather && resolve_weather(root.weather, root.maps),
            dictation: root.dictation && resolve_dictation(root.dictation))
      end

      # @param llms [Array<Puri::Core::Config::Llm>] never empty
      # @param servers [Array<Puri::Core::Config::Server>] the servers `llms` were resolved against
      # @param search [Puri::Core::Config::SearchTable, nil] a keyed `search`, or nil
      # @param thunderbird [Puri::Core::Config::ThunderbirdTable, nil] an enabled `thunderbird`, or
      #   nil; nil by default, so a config built in code reads no profile unless it says which
      # @param documents [Puri::Core::Config::Documents, nil] the `documents` folder, or nil
      # @param maps [Puri::Core::Config::MapsTable, nil] the `maps` entry, or nil
      # @param weather [Puri::Core::Config::WeatherTable, nil] the `weather` entry, or nil
      # @param dictation [Puri::Core::Config::DictationTable, nil] the `dictation` entry, or nil
      def initialize(llms:, servers:, search: nil, thunderbird: nil, documents: nil, maps: nil, weather: nil,
                     dictation: nil)
        @llms = llms.freeze
        @servers = servers.freeze
        @search = search
        @thunderbird = thunderbird
        @documents = documents
        @maps = maps
        @weather = weather
        @dictation = dictation
        freeze
      end

      # @return [Array<Puri::Core::Config::Llm>] every connection, in file order; never empty
      attr_reader :llms

      # @return [Array<Puri::Core::Config::Server>] every server, in file order, those no
      #   model names included
      attr_reader :servers

      # @return [Puri::Core::Config::SearchTable, nil] the engines `web_search` uses; nil when
      #   `search` sets neither Brave's key nor Exa's, and the agent goes without web tools
      attr_reader :search

      # @return [Puri::Core::Config::ThunderbirdTable, nil] the profile the agent reads mail and
      #   calendar from; nil when `thunderbird` says `"enabled": false`
      attr_reader :thunderbird

      # @return [Puri::Core::Config::Documents, nil] the folder the agent searches, reads and keeps
      #   its notes in; nil without a `documents` entry, and the agent has no files
      attr_reader :documents

      # @return [Puri::Core::Config::MapsTable, nil] the tiles the map under an answer draws; nil
      #   without a `maps` entry, and the agent has no place tools
      attr_reader :maps

      # @return [Puri::Core::Config::WeatherTable, nil] where the forecast comes from; nil without a
      #   `weather` entry, and the agent has no weather tool
      attr_reader :weather

      # @return [Puri::Core::Config::DictationTable, nil] the server the mic's clips go to; nil
      #   without a `dictation` entry, and the prompt has no mic
      attr_reader :dictation

      # @return [Puri::Core::Config::Llm] where conversations run: the first of `models`
      def primary_llm = @llms.first

      # @return [Puri::Core::Config::Llm] what writes the titles: {#primary_llm} with its thinking
      #   off (`D_titler_model`)
      def titler_llm = primary_llm.with(thinking: false)

      # @param env [#[]] see {.load}
      # @return [String] the user's own file, `~/.config/puri/config.json`, perhaps missing
      def self.user_path(env: ENV) = File.join(config_home(env), XDG_SUBDIR, FILENAME)

      # @param env [#[]] see {.load}
      # @return [Boolean] whether {.user_path} is there, so that {.load} doesn't fail for want of it
      def self.exists?(env: ENV) = File.file?(user_path(env:))

      # @param env [#[]]
      # @return [String] `$HOME`
      def self.home(env) = env['HOME'].to_s.empty? ? Dir.home : env['HOME']

      # @param env [#[]]
      # @return [String] `$XDG_CONFIG_HOME`, `~/.config` when unset
      def self.config_home(env)
        env['XDG_CONFIG_HOME'].to_s.empty? ? File.join(home(env), '.config') : env['XDG_CONFIG_HOME']
      end

      # Warns on stderr, never fails, when a file holding a key — a server's `api_key`, a
      # search engine's, `dictation`'s — is readable by others.
      #
      # @param path [String]
      # @param parsed [Hash{String => Object}] the file as parsed, unchecked
      # @return [void]
      def self.warn_loose_perms(path, parsed)
        return unless keys?(parsed)

        mode = File.stat(path).mode & 0o777
        return if mode.nobits?(0o077)

        warn "puri: #{path} holds a key but is readable by others " \
             "(mode #{format('%04o', mode)}); run `chmod 600 #{path}`"
      rescue SystemCallError
        nil # a courtesy, never fatal
      end

      # @param parsed [Hash{String => Object}] a file as parsed, unchecked
      # @return [Boolean] whether it holds a key
      def self.keys?(parsed)
        servers = parsed['servers']
        search = parsed['search']
        dictation = parsed['dictation']
        (servers.is_a?(Array) && servers.any? { |entry| entry.is_a?(Hash) && entry['api_key'] }) ||
          (search.is_a?(Hash) && (search['brave_key'] || search['exa_key'])) ||
          (dictation.is_a?(Hash) && dictation['api_key']) || false
      end

      # @param path [String]
      # @return [Hash{String => Object}]
      # @raise [Error] on a read failure, a JSON syntax error, or anything but an object
      def self.parse_file(path)
        parsed = JSON.parse(File.read(path, encoding: 'UTF-8'))
        raise Error, "#{path} must hold one JSON object, in { }" unless parsed.is_a?(Hash)

        parsed
      rescue JSON::ParserError => e
        raise Error, "#{path} isn't valid JSON: #{e.message}"
      rescue SystemCallError => e
        raise Error, "can't read #{path}: #{e.message}"
      end

      # @param raw [Hash{String => Object}]
      # @return [Puri::Core::Config::Root]
      # @raise [Error] its message starting with the offending value's path
      def self.map(raw)
        MAPPER.load(Root, raw, source: :json)
      rescue Typemap::DataError => e
        raise Error, e.message
      end

      # @param server [Puri::Core::Config::Server] as the file writes it
      # @return [void]
      # @raise [Error] when it has no `url`
      def self.check_url(server)
        return if server.url

        raise Error, "server #{server.id.inspect} has no url, such as http://127.0.0.1:8080: Puri talks to a model " \
                     'server, and https://puri-ai.de/server.html says how to run one on this computer'
      end

      # @param tables [Array<Puri::Core::Config::ModelTable>]
      # @param servers [Hash{String => Puri::Core::Config::Server}] every server, by id
      # @return [Array<Puri::Core::Config::Llm>]
      # @raise [Error] when a `server` is no server's id, a model is listed twice, or `params` sets
      #   the chat template's arguments to anything but an object
      def self.resolve_models(tables, servers)
        tables.each { check_model(_1, servers) }
        tables.zip(names(tables, servers)).map do |table, name|
          raise Error, "models: #{table.model.inspect} is listed twice, with nothing to tell the two apart" unless name

          server = servers.fetch(table.server)
          Llm.new(name:, server: server.url, model: table.model, api_key: server.api_key,
                  context_window: table.context_window, params: table.params, thinking: table.thinking)
        end
      end

      # @param table [Puri::Core::Config::ModelTable]
      # @param servers [Hash{String => Puri::Core::Config::Server}]
      # @return [void]
      # @raise [Error] see {.resolve_models}
      def self.check_model(table, servers)
        unless servers.key?(table.server)
          raise Error, "model #{table.model.inspect}: no server has id #{table.server.inspect}; " \
                       "known: #{servers.keys.map(&:inspect).join(', ').then { |s| s.empty? ? 'none' : s }}"
        end
        return if table.params.fetch(Llm::TEMPLATE, {}).is_a?(Hash)

        raise Error, "model #{table.model.inspect}: params.#{Llm::TEMPLATE} must be an object, in { }"
      end

      # What the model menu calls each model, the shortest that no other one shares:
      #
      #   Qwen3.5-4B
      #   ggml-org/Qwen3.5-4B-GGUF:Q4_K_M                          # beside its Q8_0
      #   ggml-org/Qwen3.5-4B-GGUF:Q4_K_M on http://box:8080       # beside the same on another server
      #   Qwen3.5-4B, no thinking
      #
      # @param tables [Array<Puri::Core::Config::ModelTable>]
      # @param servers [Hash{String => Puri::Core::Config::Server}]
      # @return [Array<String, nil>] one per table; nil for a model listed twice
      def self.names(tables, servers)
        spellings = tables.map do |table|
          short = table.model[%r{[^/]+\z}]&.sub(/-GGUF(:.*)?\z/i, '') || table.model
          [short, table.model, "#{table.model} on #{servers.fetch(table.server).url}"]
            .map { table.thinking ? _1 : "#{_1}, no thinking" }
        end
        spellings.map { |own| own.find { |name| spellings.count { _1.include?(name) } == 1 } }
      end

      # An entry with no key is no entry: the agent goes without web tools, which {PikuriCore}
      # logs. One with a key must name only engines that have theirs, and neither DuckDuckGo
      # nor an engine pikuri doesn't know.
      #
      # @param table [Puri::Core::Config::SearchTable, nil]
      # @return [Puri::Core::Config::SearchTable, nil] `table`, or nil without a key
      # @raise [Error] for an engine `table` can't use
      def self.resolve_search(table)
        return nil unless table&.keyed?

        names = Pikuri::Web::Search::Engines.resolve(engines: table.engines, brave_key: table.brave_key,
                                                     exa_key: table.exa_key)
        if table.engines && names.include?(:duckduckgo)
          raise Error, 'search.engines: duckduckgo returns no page text to read; name brave or exa'
        end

        table
      rescue ArgumentError => e
        raise Error, e.message
      end

      # Thunderbird is on unless switched off: with no profile on the machine, pikuri wires
      # nothing and says so in the log.
      #
      # @param table [Puri::Core::Config::ThunderbirdTable, nil]
      # @return [Puri::Core::Config::ThunderbirdTable, nil] nil when `enabled` is false, the
      #   defaults when the entry is absent, `profile_dir` expanded
      def self.resolve_thunderbird(table)
        table ||= ThunderbirdTable.new
        return nil unless table.enabled

        table.profile_dir ? table.with(profile_dir: File.expand_path(table.profile_dir)) : table
      end

      # @param table [Puri::Core::Config::DocumentsTable]
      # @param env [#[]]
      # @return [Puri::Core::Config::Documents]
      # @raise [Error] when the folder is no directory
      def self.resolve_documents(table, env)
        folder = File.expand_path(table.folder || desktop_documents(env))
        raise Error, "documents.folder: #{folder} is not a directory" unless File.directory?(folder)

        Documents.new(folder:)
      end

      # The desktop's own Documents folder, named in its language, as xdg-user-dirs records it:
      #
      #   XDG_DOCUMENTS_DIR="$HOME/Dokumenty"   # in ~/.config/user-dirs.dirs => ~/Dokumenty
      #
      # `~/Documents` without that line, and when it names the home itself, which is how
      # xdg-user-dirs switches a folder off: reading all of home needs a `folder` that says so.
      #
      # @param env [#[]]
      # @return [String] absolute, and perhaps missing
      def self.desktop_documents(env)
        home = home(env)
        file = File.join(config_home(env), 'user-dirs.dirs')
        line = File.file?(file) && File.foreach(file, encoding: 'UTF-8').find { _1.start_with?('XDG_DOCUMENTS_DIR=') }
        dir = line && line[/\AXDG_DOCUMENTS_DIR="(.+)"/, 1]&.sub(%r{\A\$HOME(?=/|\z)}, home)
        dir && File.expand_path(dir) != File.expand_path(home) ? File.expand_path(dir) : File.join(home, 'Documents')
      end

      # @param table [Puri::Core::Config::MapsTable]
      # @return [Puri::Core::Config::MapsTable] `table`
      # @raise [Error] when `tiles` lacks a placeholder or isn't http(s)
      def self.resolve_maps(table)
        missing = %w[{z} {x} {y}].reject { table.tiles.include?(_1) }
        raise Error, "maps.tiles: #{table.tiles} has no #{missing.join(', ')}" unless missing.empty?
        raise Error, "maps.tiles: #{table.tiles} is no http(s) URL" unless table.tiles.match?(%r{\Ahttps?://}i)

        table
      end

      # @param table [Puri::Core::Config::WeatherTable]
      # @param maps [Puri::Core::Config::MapsTable, nil] the `maps` entry, which it needs
      # @return [Puri::Core::Config::WeatherTable] `table`
      # @raise [Error] without `maps`, or when `url` isn't http(s)
      def self.resolve_weather(table, maps)
        raise Error, '"weather" needs "maps": the weather tool finds its place on OpenStreetMap' unless maps
        raise Error, "weather.url: #{table.url} is no http(s) URL" unless table.url.match?(%r{\Ahttps?://}i)

        table
      end

      # @param table [Puri::Core::Config::DictationTable]
      # @return [Puri::Core::Config::DictationTable] `table`, `model` filled in for a server
      # @raise [Error] for a language that's no code, a `url` that isn't http(s), or, without
      #   one, a key, or a `model` that names no file of a repo
      def self.resolve_dictation(table)
        unless table.language.match?(/\A(?:#{DictationTable::AUTO}|[a-z]{2,3})\z/o)
          raise Error, "dictation.language: #{table.language.inspect} is no language code such as en or de, " \
                       "nor #{DictationTable::AUTO}"
        end
        if table.url
          raise Error, "dictation.url: #{table.url} is no http(s) URL" unless table.url.match?(%r{\Ahttps?://}i)

          return table.with(model: table.model || 'whisper-1')
        end
        raise Error, 'dictation.api_key: a key goes with a url; whisper-cli here takes none' if table.api_key
        unless table.model&.match?(HubCache::FILE_MODEL)
          raise Error, 'dictation.model: without a url, Puri runs whisper-cli, which needs the model it loads, ' \
                       'org/repo:file, e.g. ggerganov/whisper.cpp:ggml-small.bin'
        end

        table
      end

      # @param env [#[]]
      # @return [String] the commands that copy {EXAMPLE} to where Puri reads it
      def self.copy_example(env)
        target = user_path(env:)
        "Puri has no built-in connection; copy the example:\n\n  " \
          "mkdir -p #{File.dirname(target).shellescape}\n  cp #{EXAMPLE.shellescape} #{target.shellescape}"
      end

      private_class_method :home, :config_home, :warn_loose_perms, :keys?, :parse_file, :map, :check_url,
                           :resolve_models, :check_model, :names, :resolve_search, :resolve_thunderbird,
                           :resolve_documents, :desktop_documents, :resolve_maps, :resolve_weather,
                           :resolve_dictation, :copy_example
    end
  end
end
