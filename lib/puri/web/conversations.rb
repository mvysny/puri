# frozen_string_literal: true

require 'cgi/escape'

module Puri
  module Web
    # The list of conversations as HTML, the drawer's, newest first:
    #
    #   Conversations.html(backend.list_conversations)
    #   # => '<ul class="conversations"><li class="conversation running" data-id="3f2…" data-title="Avocados">…'
    #
    # One rendering for every tab, so no row says which conversation a tab shows: the page marks
    # its own row, by `data-id`.
    module Conversations
      # @param summaries [Array<Puri::Protocol::ConversationSummary>] newest first
      # @return [String]
      def self.html(summaries)
        rows = summaries.map do |summary|
          id = escape(summary.id)
          title = escape(summary.title)
          %(<li class="conversation#{' running' if summary.running}" data-id="#{id}" data-title="#{title}">) +
            %(<a class="open" href="/c/#{id}">#{title}</a>) +
            %(<button type="button" class="delete" aria-label="Delete “#{title}”">×</button></li>)
        end
        %(<ul class="conversations">#{rows.join}</ul>)
      end

      # @param text [String]
      # @return [String]
      def self.escape(text) = CGI.escapeHTML(text.to_s)
      private_class_method :escape
    end
  end
end
