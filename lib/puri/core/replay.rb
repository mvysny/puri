# frozen_string_literal: true

module Puri
  module Core
    # A saved conversation's blocks, rebuilt from its pikuri history:
    #
    #   Replay.blocks(store.history(id), notebook:, thinking_log:)
    #   # => [UserMessage, Thinking, ToolLine, Thinking, Reply, Map, UserMessage, Reply]
    #
    # Each user message becomes a {Protocol::UserMessage}, each assistant message's thinking a
    # done {Protocol::Thinking}, timed by the log, and its text a {Protocol::Reply}, as
    # {TurnListener} renders one when it finishes, so a reloaded reply gets today's renderer;
    # each tool answer becomes the {Protocol::ToolLine} {ToolWording} words for
    # its call, as it did live, and with `handoffs:` the button of a draft it offered ({Handoff}),
    # under it, as live. The map of a turn's last place tool closes the turn, as live, once
    # an answer followed it. What never became a message is gone: notices, and the partial reply a
    # cancel cut off. The blocks' ids are nil, for {Conversation#restore} to assign.
    module Replay
      # @param history [Pikuri::Agent::History]
      # @param notebook [Puri::Core::Places::Notebook, nil] where a place tool's map is found
      # @param thinking_log [Puri::Core::ThinkingLog, nil] how long each thought took
      # @param handoffs [Boolean] whether a draft a tool offered draws its button again; a local
      #   head's opened in Thunderbird, and saved none
      # @return [Array<Puri::Protocol::Block>] user messages, thoughts, replies, tool lines, hand-offs
      #   and maps
      def self.blocks(history, notebook: nil, thinking_log: nil, handoffs: false)
        calls = {}
        map = nil
        answered = false
        blocks = []
        history.messages.each do |message|
          case message.role
          when 'user'
            next if message.kind == 'reference'

            blocks << map if map && answered
            map = nil
            blocks << Protocol::UserMessage.new(id: nil, text: message.content)
          when 'assistant'
            thought = message.thinking&.text
            blocks << ThinkingStream.done(thought, seconds: thinking_log&.seconds(thought)) unless thought.to_s.empty?
            message.tool_calls.each { |call| calls[call.id] = call }
            next if message.content.empty?

            answered = true
            blocks << Protocol::Reply.new(id: nil, parts: ReplyRenderer.render(message.content))
          when 'tool'
            call = calls[message.tool_call_id] or next

            blocks << ToolWording.line(call, content: message.content, summary: message.summary,
                                             offered: message.extra.key?(Handoff::KEY))
            button = Handoff.block(message.extra) if handoffs
            blocks << button if button
            drawn = notebook&.map_for(message.content.to_s)
            if drawn
              map = drawn
              answered = false
            end
          end
        end
        blocks << map if map && answered
        blocks
      end
    end
  end
end
