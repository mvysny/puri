# frozen_string_literal: true

require 'json'

module Puri
  module Web
    # Core's events as server-sent events, to every tab that shows their conversation. Core's
    # listener delivers each event; each `GET /events` subscribes and drains a queue:
    #
    #   feed = Feed.new(base: '/puri')
    #   core = backend { |event| feed.deliver(event) }   # rendered once, on Core's thread
    #   queue = feed.subscribe('3f2…')                    # a tab showing that conversation
    #   out << feed.snapshot(core.load_conversation('3f2…'))
    #   while (frame = queue.pop) do out << frame end     # nil once the feed closes
    #
    # The frames, each event's name over its JSON:
    #
    #   snapshot       blocks [{id, kind, html}], activity, status, pending, title: a whole conversation
    #   block          {id, kind, html}: a block appeared or changed, whole
    #   remove         {id}
    #   activity       {state, status}         status   {model, context, fill, detail}
    #   pending        {texts}                 conversations   {html}: to every tab
    #
    # A tab subscribes first and loads its snapshot second, so an event in between arrives twice
    # and nothing is lost; a block is re-sent whole, so the later copy wins.
    #
    # Thread-safe.
    class Feed
      # How often every tab gets a comment no client reads: a write is how a tab that vanished
      # without a word, a phone gone to sleep, frees the thread its stream parks.
      #
      # @return [Integer] seconds
      HEARTBEAT = 20

      # @param base [String] what every URL of Puri Web starts with, {Mount}'s path, for the links
      #   a frame carries: the list's, and a hand-off's `.ics`
      # @param heartbeat [Numeric, nil] seconds between {#ping}s on a thread of the feed's own;
      #   nil starts none
      def initialize(base:, heartbeat: HEARTBEAT)
        @base = base
        @mutex = Mutex.new
        @subscribers = {}
        @closed = false
        @heartbeat = heartbeat && Thread.new do
          Thread.current.name = 'puri-web heartbeat'
          sleep heartbeat until closed? || !ping
        end
      end

      # @param conversation [String, nil] the one the tab shows; nil for a tab with none yet,
      #   which gets the frames for every tab only
      # @return [Thread::Queue] SSE frames to write; nil when the feed closed. Closed already, it
      #   holds that nil alone, so a late tab drains at once.
      def subscribe(conversation)
        queue = Thread::Queue.new
        @mutex.synchronize { @closed ? queue.push(nil) : @subscribers[queue] = conversation }
        queue
      end

      # @param queue [Thread::Queue] one {#subscribe} returned; another is ignored
      # @return [void]
      def unsubscribe(queue)
        @mutex.synchronize { @subscribers.delete(queue) }
      end

      # Renders a {Protocol} event and pushes it to the tabs it concerns; one no tab draws, such
      # as dictation's, is dropped. Never blocks.
      #
      # @param event [Data] a {Protocol} event, which crosses as JSON as every event does
      #   ({Protocol.round_trip})
      # @return [void]
      def deliver(event)
        event = Protocol.round_trip(event)
        case event
        when Protocol::BlockChanged
          push(event.conversation, frame('block', Blocks.frame(event.block, base: @base)))
        when Protocol::BlockRemoved then push(event.conversation, frame('remove', { id: event.block }))
        when Protocol::ActivityChanged then push(event.conversation, frame('activity', event.activity.to_h))
        when Protocol::StatusChanged then push(event.conversation, frame('status', event.status.to_h))
        when Protocol::PendingChanged then push(event.conversation, frame('pending', { texts: event.texts }))
        when Protocol::ConversationsChanged then push(nil, conversations(event.conversations))
        end
      end

      # @param transcript [Puri::Protocol::Transcript]
      # @return [String] the frame a tab showing it starts from
      def snapshot(transcript)
        frame('snapshot', { blocks: transcript.blocks.map { Blocks.frame(_1, base: @base) },
                            activity: transcript.activity.to_h, status: transcript.status.to_h,
                            pending: transcript.pending, title: transcript.title })
      end

      # @param summaries [Array<Puri::Protocol::ConversationSummary>] newest first
      # @return [String] the frame with the list of conversations
      def conversations(summaries) = frame('conversations', { html: Conversations.html(summaries, base: @base) })

      # Sends every tab a comment.
      #
      # @return [Boolean] false once the feed is closed
      def ping = push(nil, ": ping\n\n")

      # Ends every tab's stream and refuses new ones, so a server stopping waits for no stream.
      # Idempotent.
      #
      # @return [void]
      def close
        @mutex.synchronize do
          @closed = true
          @subscribers.each_key { _1.push(nil) }
          @subscribers.clear
        end
        @heartbeat&.wakeup if @heartbeat&.alive?
      rescue ThreadError
        nil # the heartbeat ended between the check and the wakeup
      end

      # @return [Boolean]
      def closed? = @mutex.synchronize { @closed }

      private

      # @param conversation [String, nil] nil for every tab
      # @param frame [String]
      # @return [Boolean] false once the feed is closed
      def push(conversation, frame)
        queues = @mutex.synchronize do
          return false if @closed

          @subscribers.filter_map { |queue, shows| queue if conversation.nil? || shows == conversation }
        end
        queues.each { _1.push(frame) }
        true
      end

      # @param event [String]
      # @param data [Hash{Symbol => Object}]
      # @return [String]
      def frame(event, data) = "event: #{event}\ndata: #{JSON.generate(data)}\n\n"
    end
  end
end
