# frozen_string_literal: true

module Puri
  module Protocol
    # Everything the settings window edits, what {SetupBackend#load_settings} reads and
    # {SetupBackend#save_settings} writes.
    #
    #   settings = client.load_settings
    #   settings = settings.with_server(ServerSettings.new(url: 'http://box:8080'))   # gets an id
    #   settings = settings.with_model(ModelSettings.new(server: 's2', model: 'Ornith-1.5'))
    #   client.save_settings(settings.with(weather: false))   # => [], or what's wrong
    #
    # A feature that is off keeps its other values, so switching it on again starts from them.
    #
    # @!attribute [r] servers
    #   @return [Array<Puri::Protocol::ServerSettings>] ids unique
    # @!attribute [r] models
    #   @return [Array<Puri::Protocol::ModelSettings>] the first is the default, and writes the titles
    # @!attribute [r] mail
    #   @return [Boolean] whether Puri reads Thunderbird's mail, contacts and calendar
    # @!attribute [r] mail_profile
    #   @return [String, nil] Thunderbird's profile folder; nil to find it
    # @!attribute [r] documents
    #   @return [Boolean] whether Puri reads the documents, and keeps notes
    # @!attribute [r] documents_folder
    #   @return [String, nil] nil for the desktop's own Documents folder
    # @!attribute [r] places
    #   @return [Boolean] whether Puri finds places and routes
    # @!attribute [r] tiles
    #   @return [String, nil] the map tile server's URL template; nil for OpenStreetMap's own
    # @!attribute [r] weather
    #   @return [Boolean] whether Puri tells the weather, which needs `places`
    # @!attribute [r] weather_url
    #   @return [String, nil] an Open-Meteo server; nil for the public one
    # @!attribute [r] dictation
    #   @return [Boolean] whether the prompt has a mic
    # @!attribute [r] dictation_model
    #   @return [String, nil] the Whisper file Puri runs itself, `org/repo:file`
    # @!attribute [r] dictation_language
    #   @return [String, nil] a code such as `de`; nil or `auto` to detect it
    # @!attribute [r] dictation_url
    #   @return [String, nil] a transcription server in place of `dictation_model`
    # @!attribute [r] dictation_key
    #   @return [String, nil] that server's key
    # @!attribute [r] dictation_server_model
    #   @return [String, nil] the model's name on that server; nil for its default
    # @!attribute [r] brave_key
    #   @return [String, nil] with neither key, Puri has no web search
    # @!attribute [r] exa_key
    #   @return [String, nil]
    # @!attribute [r] search_engines
    #   @return [Array<String>, nil] the engines to use once they have a key, in order; nil for all.
    #     No window shows it
    class Settings < Data.define(:servers, :models, :mail, :mail_profile, :documents, :documents_folder, :places,
                                 :tiles, :weather, :weather_url, :dictation, :dictation_model, :dictation_language,
                                 :dictation_url, :dictation_key, :dictation_server_model, :brave_key, :exa_key,
                                 :search_engines)
      # @param id [String]
      # @return [Puri::Protocol::ServerSettings, nil]
      def server(id) = servers.find { _1.id == id }

      # Puts `server` in place of the one with its id, or adds it, making up an id.
      #
      # @param server [Puri::Protocol::ServerSettings]
      # @return [Puri::Protocol::Settings]
      def with_server(server)
        return with(servers: servers.map { _1.id == server.id ? server : _1 }) if server.id

        id = (1..).lazy.map { "s#{_1}" }.find { |made| server(made).nil? && models.none? { _1.server == made } }
        with(servers: [*servers, server.with(id:)])
      end

      # @param id [String]
      # @return [Puri::Protocol::Settings] a model that ran on it keeps naming it
      def without_server(id) = with(servers: servers.reject { _1.id == id })

      # @param model [Puri::Protocol::ModelSettings]
      # @param at [Integer, nil] which model it replaces; nil adds it
      # @return [Puri::Protocol::Settings]
      def with_model(model, at: nil)
        return with(models: [*models, model]) unless at

        with(models: models.each_with_index.map { |old, i| i == at ? model : old })
      end

      # @param at [Integer]
      # @return [Puri::Protocol::Settings]
      def without_model(at) = with(models: models.reject.with_index { |_, i| i == at })

      # @param at [Integer] which model becomes the default, the first
      # @return [Puri::Protocol::Settings]
      def with_default_model(at) = with(models: [models.fetch(at), *without_model(at).models])
    end
  end
end
