# frozen_string_literal: true

module Puri
  module Dummy
    # One turn of a {Backend} conversation, on a thread of its own as a pikuri agent's turn is. A
    # {Script} drives it through the steps a real turn takes, each reported as the events a
    # real Core would send:
    #
    #   turn.think('Searching the web…')            # ActivityChanged(working), then a pause
    #   turn.ponder('The user asks about…')         # a Thinking streamed per word, then done
    #   turn.tool('🔍 Searched: "avocado"')         # a ToolLine block
    #   turn.handoff(Core::Handoff::OFFER.mail(draft))   # under offers: a Handoff block
    #   turn.stream("Keep it **cold**.")            # a Reply re-sent per word, ActivityChanged(streaming)
    #   turn.confirm('Move “Dentist”…?', 'Update', destructive: true)
    #   # => :approved, :rejected, or [:redirected, "make it Wednesday"]
    #
    # Every pause and every wait is where {#cancel} lands: the step raises {Cancelled}, and
    # {#run} ends the turn with a "Cancelled" notice, keeping what had streamed.
    #
    # == Threading
    #
    # {#run} is the turn's thread; {#cancel}, {#answer} and {#redirect} come from any thread
    # through a queue the steps wait on.
    class Turn
      # Raised inside a step once the turn is cancelled.
      class Cancelled < StandardError; end

      # @param session [Puri::Dummy::Session] whose conversation the blocks go to
      # @param lock [Monitor] the backend's, which also guards the pending confirmation
      # @param think [Float] seconds a {#think} step takes
      # @param pace [Float] seconds between streamed words
      # @param aloud [Boolean] whether {#ponder} shows the thinking, false for a model with
      #   thinking off
      # @param offers [Boolean] whether a draft is offered as a button, see {#offers?}
      def initialize(session, lock:, think:, pace:, aloud: true, offers: false)
        @session = session
        @offers = offers
        @conversation = session.conversation
        @lock = lock
        @think = think
        @pace = pace
        @aloud = aloud
        @control = Thread::Queue.new
        @pending = nil
        @question = ''
        @written = 0
      end

      # @return [String] the message {#run} answers
      attr_reader :question

      # @return [Integer] characters {#stream} has written
      attr_reader :written

      # @return [Boolean] whether a draft is offered to the user's device as a button, Puri Web's,
      #   rather than opened in Thunderbird, Desktop's
      def offers? = @offers

      # Plays the script for `text` to the end, a cancel or a failure, then hands the
      # conversation back to idle.
      #
      # @param text [String] the user's message
      # @return [void]
      def run(text)
        @question = text
        Script.run(self, text)
      rescue Cancelled
        settle('cancelled')
        @conversation.add(Protocol::Notice.new(id: nil, text: 'Cancelled', error: false))
      rescue StandardError => e
        settle('cancelled')
        @conversation.add(Protocol::Notice.new(id: nil, text: e.message, error: true))
      ensure
        @session.finish(self)
      end

      # @return [void]
      def cancel = @control << [:cancel]

      # @param confirmation [String] block id; one not pending is ignored
      # @param approved [Boolean]
      # @return [void]
      def answer(confirmation, approved)
        @control << [:answer, approved] if confirmation == @pending&.id
      end

      # @param text [String] typed while a confirmation waits
      # @return [void]
      def redirect(text) = @control << [:redirect, text]

      # @return [Boolean] whether a confirmation waits for the user
      def confirming? = !@pending.nil?

      # @param status [String] the status line under the progress bar
      # @param seconds [Float]
      # @return [void]
      def think(status, seconds = @think)
        @conversation.activity = Protocol::Activity.new(state: 'working', status:)
        pause(seconds)
      end

      # Streams the model's thinking into a {Protocol::Thinking}, a word at a time, and closes
      # it, as Core does once the model moves on; a cancel closes it too.
      #
      # @param text [String]
      # @return [void]
      def ponder(text)
        return unless @aloud

        stream = Core::ThinkingStream.new
        thought = nil
        text.scan(/\s*\S+/).each do |word|
          if thought
            thought = @conversation.put(stream.append(word).with(id: thought.id))
          else
            thought = @conversation.add(stream.append(word.lstrip))
            @conversation.activity = Core::TurnListener::THINKING_ALOUD
          end
          pause(@pace)
        end
      ensure
        @conversation.put(stream.close.with(id: thought.id)) if thought
      end

      # @param text [String] the step, worded
      # @param error [Boolean]
      # @param markup [String, nil] the same line as Pango markup, a credit linked
      # @return [void]
      def tool(text, error: false, markup: nil)
        @conversation.add(Protocol::ToolLine.new(id: nil, text:, error:, markup:))
      end

      # The button of a draft offered to the user's device, as Core draws it under its tool line.
      #
      # @param extra [Hash{String => String}] what `Core::Handoff::OFFER` handed the tool
      # @return [void]
      def handoff(extra)
        @conversation.add(Core::Handoff.block(extra))
      end

      # Closes the turn's answer with a map, as Core does once a turn with a place tool ends.
      #
      # @param pins [Array<Puri::Protocol::Pin>]
      # @param line [Array<Array<Float>>]
      # @param note [String, nil] Pango markup
      # @return [void]
      def map(pins, line: [], note: nil)
        @conversation.add(Protocol::Map.new(id: nil, tiles: TileServer.url, license: Core::Places::LICENSE, pins:,
                                            line:, note:))
      end

      # Streams Markdown into a new {Protocol::Reply}, a word at a time.
      #
      # @param markdown [String]
      # @return [void]
      def stream(markdown)
        reply = @conversation.add(Protocol::Reply.new(id: nil, parts: []))
        @conversation.activity = Protocol::Activity.new(state: 'streaming')
        stream = Core::ReplyStream.new
        markdown.scan(/\s*\S+/).each do |word|
          pause(@pace)
          @written += word.size
          reply = reply.with(parts: stream.append(word))
          @conversation.put(reply)
        end
        final = stream.finish
        @conversation.put(reply.with(parts: final)) unless final == reply.parts
      end

      # Asks the user and waits for the answer.
      #
      # @param question [String]
      # @param approve_label [String]
      # @param destructive [Boolean]
      # @return [Symbol, Array(Symbol, String)] `:approved`, `:rejected` or `[:redirected, text]`
      # @raise [Cancelled]
      def confirm(question, approve_label, destructive:)
        @lock.synchronize do
          @pending = @conversation.add(Protocol::Confirmation.new(id: nil, question:, approve_label:,
                                                                  destructive:, state: 'pending'))
        end
        @conversation.activity = Protocol::Activity.new(state: 'confirming')
        case @control.pop
        in [:answer, true] then settle('approved') && :approved
        in [:answer, false] then settle('rejected') && :rejected
        in [:redirect, text] then settle('redirected') && [:redirected, text]
        in [:cancel] then raise Cancelled
        end
      end

      private

      # @param seconds [Float]
      # @return [void]
      # @raise [Cancelled]
      def pause(seconds)
        command = @control.pop(timeout: seconds)
        raise Cancelled if command == [:cancel]
      end

      # Gives the pending confirmation its final state, if there is one.
      #
      # @param state [String]
      # @return [Boolean] true
      def settle(state)
        @lock.synchronize do
          @conversation.put(@pending.with(state:)) if @pending
          @pending = nil
        end
        true
      end
    end
  end
end
