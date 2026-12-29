# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'

module Puri
  module Setup
    # A model server the config gives a `url`, asked whether it serves a model:
    #
    #   server = ModelServer.new('http://192.168.122.1:9081')
    #   server.serves?('Ornith-1.5')   # => true
    #   server.models                  # => ["Granite-4.2-3B", "Ornith-1.5", …]
    #   server.instead_of('Ornith-1.5')   # => nil; the id of the one model it runs, when it's another
    #
    # One `GET /v1/models`, which every OpenAI-compatible server answers and which loads no model,
    # even on a llama.cpp router; a llama-server of one model serves whatever name Puri asks for
    # (`R_llama_models`). Then, of a llama.cpp alone, one `GET /props` to try the key: apt's lists
    # its model to anyone, and would refuse only Puri's first question.
    class ModelServer
      # Raised when the server can't be asked, its message what the user reads after a colon:
      # "connection refused".
      class Error < StandardError; end

      # @return [Integer] seconds to connect, and again to read
      TIMEOUT = 5

      # @return [Array<String>] the statuses that refuse a key, or the lack of one
      REFUSED = %w[401 403].freeze

      # @return [String] the path every OpenAI-compatible server lists its models at
      MODELS = '/v1/models'

      # @param url [String] as the config has it, with or without `/v1`
      # @param api_key [String, nil]
      def initialize(url, api_key: nil)
        @root = url.strip.chomp('/').delete_suffix('/v1')
        @api_key = api_key
      end

      # @param model [String] one the config names
      # @return [Boolean]
      # @raise [Puri::Setup::ModelServer::Error]
      def serves?(model)
        named?(model) || single?
      end

      # A llama-server of one model answers with it whatever name it's asked for, so nothing else
      # would tell the user that the config and the server's own command disagree.
      #
      # @param model [String] one the config names
      # @return [String, nil] the id of the model that answers in its place; nil when it's the same,
      #   or the server runs the models by name
      # @raise [Puri::Setup::ModelServer::Error]
      def instead_of(model)
        return if named?(model) || !single?

        id = models.first
        id unless bare(id) == bare(model)
      end

      # @return [Array<String>] each model's id, in the server's order
      # @raise [Puri::Setup::ModelServer::Error]
      def models = listing.map { _1['id'] }

      private

      # @param model [String]
      # @return [Boolean] whether the list has it, by id or alias
      def named?(model) = listing.any? { _1['id'] == model || Array(_1['aliases']).include?(model) }

      # @return [Boolean] whether it's a llama-server of one model, not a router
      def single? = listing.one? && llama?(listing) && !listing.first.key?('status')

      # @param list [Array<Hash{String => Object}>]
      # @return [Boolean]
      def llama?(list) = list.any? { _1['owned_by'] == 'llamacpp' }

      # apt's llama-server lists its model by the file's name, `Qwen3.5-4B-Q4_K_M.gguf` for the
      # config's `ggml-org/Qwen3.5-4B-GGUF:Q4_K_M`.
      #
      # @param name [String]
      # @return [String] what the two have in common, `qwen3.5-4b-q4_k_m`
      def bare(name) = name.downcase.split('/').last.to_s.delete_suffix('.gguf').sub(/-gguf(?=:|\z)/, '').tr(':', '-')

      # @return [Array<Hash{String => Object}>] the answer's `data`, asked for once
      # @raise [Puri::Setup::ModelServer::Error] when it refuses the key too
      def listing
        @listing ||= begin
          response = get(MODELS)
          raise Error, refusal(response) unless response.is_a?(Net::HTTPSuccess)

          list = parse(response.body)
          props = get('/props') if llama?(list)
          raise Error, refusal(props) if props && REFUSED.include?(props.code)

          list
        end
      end

      # @param response [Net::HTTPResponse] not a success
      # @return [String] what the user reads of it
      def refusal(response)
        if REFUSED.include?(response.code)
          @api_key ? 'it refused the key it was given' : 'it wants a key, and Puri has none for it'
        elsif response.body.to_s.include?(Core::ModelLoad::LOADING)
          "it's still loading its model, or downloading it"
        else
          "it answered #{response.code} #{response.message}"
        end
      end

      # @param path [String] below the server's root
      # @return [Net::HTTPResponse] whatever its status
      # @raise [Puri::Setup::ModelServer::Error]
      def get(path)
        uri = URI("#{@root}#{path}")
        raise Error, "its address doesn't start with http:// or https://" unless uri.is_a?(URI::HTTP) && uri.host

        request = Net::HTTP::Get.new(uri)
        request['Authorization'] = "Bearer #{@api_key}" if @api_key
        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https',
                                            open_timeout: TIMEOUT, read_timeout: TIMEOUT) { _1.request(request) }
      rescue URI::InvalidURIError
        raise Error, "its address isn't one"
      rescue Net::OpenTimeout, Net::ReadTimeout
        raise Error, "it didn't answer in #{TIMEOUT} seconds"
      rescue SystemCallError => e
        raise Error, SystemCallError.new(nil, e.errno).message.downcase # without Net::HTTP's wrapping
      rescue SocketError, IOError, OpenSSL::SSL::SSLError => e
        raise Error, e.message
      rescue Net::HTTPBadResponse, Net::HTTPHeaderSyntaxError
        raise Error, "what answers there isn't a web server"
      end

      # @param body [String]
      # @return [Array<Hash{String => Object}>]
      # @raise [Puri::Setup::ModelServer::Error] for anything but a list of models
      def parse(body)
        json = JSON.parse(body)
        data = json['data'] if json.is_a?(Hash)
        return data if data.is_a?(Array) && data.all? { _1.is_a?(Hash) && _1['id'].is_a?(String) }

        raise Error, "its answer to #{MODELS} is no list of models"
      rescue JSON::ParserError
        raise Error, "its answer to #{MODELS} isn't JSON"
      end
    end
  end
end
