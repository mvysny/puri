# frozen_string_literal: true

module Puri
  module Protocol
    # The methods Desktop calls on Core. A backend includes this module and overrides every
    # method; the bodies here only raise. Calls come from the GTK main loop and return at once:
    # a turn runs on Core's own thread and reports through events ({BlockChanged},
    # {ActivityChanged}, {StatusChanged}, {PendingChanged}, {ConversationsChanged}), and so does
    # dictation ({DictationChanged}).
    #
    #   id = backend.ask(nil, 'reschedule my dentist in the calendar')   # a new conversation
    #   # … BlockChanged(Confirmation(state: 'pending')) arrives …
    #   backend.answer(id, 'b4', true)            # Update; false is Cancel
    #   backend.ask(id, 'make it Wednesday')      # typed while it waits: a redirect
    #   backend.cancel(id)                        # Escape
    module Backend
      # Sends the user's message. With a confirmation pending, the message answers it as a
      # redirect: the model follows the words and proposes again. With a turn running, it waits,
      # in {PendingChanged}, until the turn reads it.
      #
      # @param conversation [String, nil] the conversation to continue; nil starts a new one
      # @param text [String] what the user typed
      # @return [String] the conversation's id, new when `conversation` was nil
      def ask(conversation, text)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Stops the running turn, if any; a pending confirmation ends as `cancelled`.
      #
      # @param conversation [String]
      # @return [void]
      def cancel(conversation)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Answers a pending {Confirmation}; one already answered is left alone.
      #
      # @param conversation [String]
      # @param confirmation [String] the {Confirmation}'s block id
      # @param approved [Boolean] true for its approve button, false for Cancel
      # @return [void]
      def answer(conversation, confirmation, approved)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # @return [Array<Puri::Protocol::ConversationSummary>] newest first
      def list_conversations
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # @param conversation [String]
      # @return [Puri::Protocol::Transcript]
      # @raise [ArgumentError] for an unknown id
      def load_conversation(conversation)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # @return [Puri::Protocol::Models]
      def list_models
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Picks the model for a conversation's next turn, and for every new conversation after; a
      # running turn ends on its own. A {StatusChanged} follows.
      #
      # @param conversation [String, nil] nil picks for new conversations only
      # @param model [String] one of {Models#names}
      # @return [void]
      # @raise [ArgumentError] for an unknown conversation or model
      def select_model(conversation, model)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Forgets a conversation, cancelling its turn first.
      #
      # @param conversation [String]
      # @return [void]
      def delete_conversation(conversation)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # The calendar file a `puri:event` {Handoff} opens on a device.
      #
      #   backend.event_file('puri:event?title=Dentist&start=2026-07-20T14%3A00%3A00%2B03%3A00')
      #   # => "BEGIN:VCALENDAR\r\n…SUMMARY:Dentist\r\nDTSTART:20260720T110000Z\r\n…"
      #
      # @param uri [String] a {Handoff}'s
      # @return [String] iCalendar text, one event
      # @raise [ArgumentError] for a URI that isn't a `puri:event` with a title and a start
      def event_file(uri)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # What the desktop opens for a {Handoff} the user clicked: a new mail's `mailto:` as it is, or
      # the file of a reply or an event, written for it.
      #
      #   backend.stage_handoff('puri:event?title=Dentist&start=2026-07-20T14%3A00%3A00%2B03%3A00')
      #   # => "file:///home/u/.cache/pikuri/temp-3f9c/event.ics"
      #
      # @param uri [String] a {Handoff}'s
      # @return [String] a `mailto:` or a `file:` URI
      # @raise [ArgumentError] for a URI outside {Handoff}'s vocabulary
      # @raise [SystemCallError] when the file can't be written
      def stage_handoff(uri)
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # @return [Boolean] whether the prompt has a mic: false, and the dictation methods do
      #   nothing, without a transcription server
      def dictation_available?
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # F5: starts listening, or stops and transcribes what was heard; a press while it
      # transcribes does nothing. {DictationChanged} reports each step, its `idle` carrying the
      # text.
      #
      # @return [void]
      def toggle_dictation
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end

      # Escape: drops the recording, or the transcription on its way, and clears a failure;
      # nothing is inserted.
      #
      # @return [void]
      def cancel_dictation
        raise NotImplementedError, "#{self.class} must implement #{__method__}"
      end
    end
  end
end
