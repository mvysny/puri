# frozen_string_literal: true

require 'sinatra/base'
require 'socket'

module Puri
  module Web
    # The page and the calls it makes, over a {Protocol::Backend}:
    #
    #   app = App.new(backend: core, feed:)   # a Rack app; Gate and Mount go in front of it
    #
    # Each under {Mount}'s path, which the page's links and its scripts' calls start with:
    #
    #   GET  /                 a new conversation, nothing asked yet
    #   GET  /c/:id            a conversation, rendered whole, so the first paint needs no script
    #   GET  /events           ?conversation=… its frames ({Feed}), from the whole of it first
    #   POST /ask              conversation (empty for a new one), prompt → the conversation's id
    #   POST /cancel           conversation
    #   POST /answer           conversation, confirmation (its block id), approved ("true" or not)
    #   POST /delete           conversation
    #   GET  /event.ics        ?uri=… the calendar file of a `puri:event` hand-off
    #
    # The page renders what the backend holds and the stream keeps it current; nothing here keeps
    # a conversation's state. An unknown conversation is a 404.
    #
    # == Threading
    #
    # Each `GET /events` parks a server thread for as long as its tab stays, draining the
    # {Feed}; closing the feed releases them all, which a stopping server needs.
    class App < Sinatra::Base
      # What a page may load: its own files, nothing else. A markup tag that reached the page
      # anyway can fetch nothing ({Markup}), and a script runs only from `web/public/js`.
      #
      # @return [String]
      CONTENT_SECURITY_POLICY = ["default-src 'self'", "object-src 'none'", "base-uri 'none'", "form-action 'self'",
                                 "frame-ancestors 'none'"].join('; ')

      # @return [String] the title of a page with no conversation yet
      NEW_TITLE = 'Puri'

      set :root, File.expand_path('../../../web', __dir__)
      set :erb, escape_html: true
      # Production's host check admits any Host: behind `tailscale serve` it is the tailnet name.
      set :environment, :production
      set :dump_errors, true
      # Refused, not let through with its session dropped, which is Sinatra's default and no
      # defence here: a browser re-sends the password it cached to a post another site makes, which
      # would then type into Puri. Such a post carries its own Origin, and gets a 403.
      set :protection, reaction: :deny
      mime_type :webmanifest, 'application/manifest+json'

      # @param backend [Puri::Protocol::Backend] the conversations, Core's or a stand-in
      # @param feed [Puri::Web::Feed] which Core's events reach
      def initialize(backend:, feed:)
        super()
        @backend = backend
        @feed = feed
      end

      before do
        headers 'Content-Security-Policy' => CONTENT_SECURITY_POLICY, 'Referrer-Policy' => 'no-referrer'
      end

      get '/' do
        page(nil, NEW_TITLE, [], Protocol::Activity::IDLE, Protocol::Status.new(model: @backend.list_models.selected),
             [])
      end

      get '/c/:id' do
        transcript = known { @backend.load_conversation(params['id']) }
        page(transcript.conversation, transcript.title, transcript.blocks, transcript.activity, transcript.status,
             transcript.pending)
      end

      # Subscribes before it loads, so an event in between comes twice rather than never.
      get '/events' do
        conversation = present(params['conversation'])
        queue = @feed.subscribe(conversation)
        begin
          first = [@feed.conversations(@backend.list_conversations)]
          first << @feed.snapshot(@backend.load_conversation(conversation)) if conversation
        rescue ArgumentError
          @feed.unsubscribe(queue)
          halt 404, 'no such conversation'
        end
        content_type 'text/event-stream'
        headers 'Cache-Control' => 'no-cache'
        socket = env['puma.socket']
        stream do |out|
          uncork(socket)
          first.each { out << _1 }
          while (frame = queue.pop)
            out << frame
          end
        rescue IOError, SystemCallError
          nil # the tab went away mid-write
        ensure
          @feed.unsubscribe(queue)
        end
      end

      post '/ask' do
        prompt = params['prompt'].to_s
        halt 422, 'nothing to send' if prompt.strip.empty?
        id = known { @backend.ask(present(params['conversation']), prompt) }
        content_type 'text/plain'
        id
      end

      post '/cancel' do
        known { @backend.cancel(params['conversation'].to_s) }
        status 204
      end

      post '/answer' do
        approved = params['approved'] == 'true'
        known { @backend.answer(params['conversation'].to_s, params['confirmation'].to_s, approved) }
        status 204
      end

      post '/delete' do
        known { @backend.delete_conversation(params['conversation'].to_s) }
        status 204
      end

      # Served from its URI alone, so it needs no conversation: the URI holds all it says. Text,
      # never a `blob:` or `data:` URL, which a home-screen app is reported to refuse.
      get '/event.ics' do
        ics = begin
          @backend.event_file(params['uri'].to_s)
        rescue ArgumentError
          halt 404, 'no such event'
        end
        content_type 'text/calendar; charset=utf-8'
        headers 'Content-Disposition' => 'inline; filename="event.ics"'
        ics
      end

      private

      # @param conversation [String, nil] its id; nil for a new one
      # @param title [String]
      # @param blocks [Array<Puri::Protocol::Block>]
      # @param activity [Puri::Protocol::Activity]
      # @param status [Puri::Protocol::Status]
      # @param pending [Array<String>]
      # @return [String] the page
      def page(conversation, title, blocks, activity, status, pending)
        erb :index, locals: { conversation:, title:, blocks:, activity:, status:, pending:,
                              conversations: Conversations.html(@backend.list_conversations,
                                                                base: request.script_name) }
      end

      # Runs a backend call, a conversation it doesn't hold being a 404.
      #
      # @yieldreturn [Object]
      # @return [Object] what the block returned
      def known
        yield
      rescue ArgumentError
        halt 404, 'no such conversation'
      end

      # @param value [String, nil] a parameter
      # @return [String, nil] nil for an empty one
      def present(value) = value.to_s.empty? ? nil : value.to_s

      # Lets each frame leave at once. Puma corks a response's socket until its body ends, which
      # an event stream never does, and Linux then holds a short write up to 200 ms.
      #
      # @param socket [Object, nil] `env['puma.socket']`
      # @return [void]
      def uncork(socket)
        return unless defined?(Socket::TCP_CORK)

        io = socket.respond_to?(:to_io) ? socket.to_io : nil
        io.setsockopt(Socket::IPPROTO_TCP, Socket::TCP_CORK, 0) if io.is_a?(TCPSocket)
      rescue IOError, SystemCallError => e
        warn "puri-web: can't uncork an event stream: #{e.class}: #{e.message}"
      end
    end
  end
end
