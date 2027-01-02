# frozen_string_literal: true

module Puri
  module Core
    # The user's `config.json` as the {Protocol::Settings} a window edits, and back:
    #
    #   settings = SettingsFile.load
    #   SettingsFile.save(settings.with(weather: false))   # the file's "weather" entry is gone
    #
    # A feature is on when its entry is there (Thunderbird's has a switch in it, and `release_check` is
    # one). One that is off
    # has no values in the file, so {Config::EXAMPLE} gives what it starts from when switched on.
    # Saving loses nothing the window doesn't show: a model's `params` cross as JSON text.
    module SettingsFile
      # @return [Array<String>] every engine a `<name>_key` can turn on
      ENGINES = %w[brave exa].freeze

      # @param env [#[]] see {Config.load}
      # @return [Puri::Protocol::Settings] whose values may still contradict each other
      # @raise [Puri::Core::Config::Error] when the file is missing, malformed or misshapen
      def self.load(env: ENV)
        root = Config.map(Config.read(env:))
        Protocol::Settings.new(
          servers: root.servers.map { Protocol::ServerSettings.new(**_1.to_h) },
          models: root.models.map { |table| model_settings(table) },
          mail: root.thunderbird.nil? || root.thunderbird.enabled, mail_profile: root.thunderbird&.profile_dir,
          documents: !root.documents.nil?, documents_folder: root.documents&.folder,
          places: !root.maps.nil?, tiles: unless_default(root.maps&.tiles, example.maps.tiles),
          weather: !root.weather.nil?, weather_url: unless_default(root.weather&.url, Weather::OpenMeteo::URL),
          release_check: root.release_check,
          brave_key: root.search&.brave_key, exa_key: root.search&.exa_key, search_engines: search_engines(root.search),
          **dictation_settings(root.dictation)
        )
      end

      # @param settings [Puri::Protocol::Settings]
      # @param env [#[]] see {Config.load}
      # @return [void]
      # @raise [Puri::Core::Config::Error] for a mistake, the file then untouched
      # @raise [SystemCallError] when it can't be written
      def self.save(settings, env: ENV) = Config.write(to_h(settings), env:)

      # A setting that needs another, the weather places, goes with
      # it, as its row in the window does.
      #
      # @param settings [Puri::Protocol::Settings]
      # @return [Hash{String => Object}] what the file holds, the entries in {Config::EXAMPLE}'s order
      def self.to_h(settings)
        {
          'thunderbird' => { 'enabled' => settings.mail, 'profile_dir' => text(settings.mail_profile) }.compact,
          'documents' => ({ 'folder' => text(settings.documents_folder) }.compact if settings.documents),
          'maps' => ({ 'tiles' => text(settings.tiles) || example.maps.tiles } if settings.places),
          'weather' => ({ 'url' => text(settings.weather_url) }.compact if settings.weather && settings.places),
          'dictation' => (dictation(settings) if settings.dictation),
          'search' => search(settings),
          'release_check' => (false unless settings.release_check),
          'servers' => settings.servers.map { server(_1) },
          'models' => settings.models.map { model(_1) }
        }.compact
      end

      # @param value [String, nil] what an entry holds
      # @return [String, nil] stripped; nil when nothing is left
      def self.text(value) = value.to_s.strip.then { _1 unless _1.empty? }

      # @return [Puri::Core::Config::Root] what the file starts as, with the defaults the config has none of
      def self.example = Config.map(JSON.parse(File.read(Config::EXAMPLE)))

      # @param value [String, nil]
      # @param default [String]
      # @return [String, nil] nil for the default, which an empty field stands for
      def self.unless_default(value, default) = (value unless value == default)

      # @param table [Puri::Core::Config::ModelTable]
      # @return [Puri::Protocol::ModelSettings]
      def self.model_settings(table)
        Protocol::ModelSettings.new(**table.to_h, params: table.params.empty? ? nil : JSON.generate(table.params))
      end

      # @param table [Puri::Core::Config::DictationTable, nil]
      # @return [Hash{Symbol => Object}] the settings' `dictation` members
      def self.dictation_settings(table)
        { dictation: !table.nil?, dictation_url: table&.url || Config::DictationTable::URL,
          dictation_key: table&.api_key, dictation_model: unless_default(table&.model, Config::DictationTable::MODEL),
          dictation_language: unless_default(table&.language, Config::DictationTable::AUTO) }
      end

      # @param settings [Puri::Protocol::Settings]
      # @return [Hash{String => String}]
      def self.dictation(settings)
        { 'url' => text(settings.dictation_url) || Config::DictationTable::URL,
          'api_key' => text(settings.dictation_key), 'model' => text(settings.dictation_model),
          'language' => text(settings.dictation_language) }.compact
      end

      # The file's `engines`, then those it has no key for: a key added in the window then turns its engine
      # on, while one the file has a key for but leaves out stays out.
      #
      # @param table [Puri::Core::Config::SearchTable, nil]
      # @return [Array<String>, nil] nil without `engines`, which means every engine with a key
      def self.search_engines(table)
        table&.engines && (table.engines | ENGINES.reject { text(table.public_send("#{_1}_key")) })
      end

      # @param settings [Puri::Protocol::Settings]
      # @return [Hash{String => Object}, nil] nil without a key; an engine whose key is gone is
      #   dropped from the `engines` no window shows
      def self.search(settings)
        keys = { 'brave' => text(settings.brave_key), 'exa' => text(settings.exa_key) }.compact
        return if keys.empty?

        engines = settings.search_engines&.select { keys.key?(_1) }
        { **keys.transform_keys { "#{_1}_key" }, 'engines' => (engines unless engines.to_a.empty?) }.compact
      end

      # @param settings [Puri::Protocol::ServerSettings]
      # @return [Hash{String => Object}]
      def self.server(settings)
        { 'id' => settings.id, 'url' => text(settings.url), 'api_key' => text(settings.api_key),
          'max_concurrent_requests' => settings.max_concurrent_requests }.compact
      end

      # @param settings [Puri::Protocol::ModelSettings]
      # @return [Hash{String => Object}]
      def self.model(settings)
        { 'server' => settings.server, 'model' => settings.model, 'thinking' => settings.thinking,
          'context_window' => settings.context_window,
          'params' => settings.params && JSON.parse(settings.params) }.compact
      end

      private_class_method :text, :example, :unless_default, :model_settings, :dictation_settings, :dictation,
                           :search_engines, :search, :server, :model
    end
  end
end
