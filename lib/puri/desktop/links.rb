# frozen_string_literal: true

module Puri
  module Desktop
    # Plain text for a label that takes markup, its web addresses made clickable:
    #
    #   Links.markup("Q&A: https://puri-ai.de/server.html says how.")
    #   # => 'Q&amp;A: <a href="https://puri-ai.de/server.html">https://puri-ai.de/server.html</a> says how.'
    module Links
      # Ends before the full stop or comma of the sentence around it.
      #
      # @return [Regexp]
      ADDRESS = %r{https://[\w./#-]*[\w/#]}

      # @param text [String]
      # @return [String]
      def self.markup(text)
        Protocol::Markup.escape(text).gsub(ADDRESS) { |url| %(<a href="#{url}">#{url}</a>) }
      end
    end
  end
end
