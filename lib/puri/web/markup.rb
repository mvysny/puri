# frozen_string_literal: true

module Puri
  module Web
    # {Protocol::Markup} as HTML, tag by tag:
    #
    #   Markup.html('<span size="x-large" weight="bold">Avocados</span>: <tt>x &lt; y</tt>')
    #   # => '<span class="size-x-large weight-bold">Avocados</span>: <code>x &lt; y</code>'
    #
    # A `<span>`'s attributes become classes, since the page's CSP refuses inline styles, and
    # `style.css` draws each. Anything outside the vocabulary is escaped, so it shows as text and
    # never as a tag: a page's `<img>` loads nothing. Line breaks stay text, for `pre-wrap`.
    module Markup
      # The HTML element each tag of {Protocol::Markup::TAGS} becomes.
      #
      # @return [Hash{String => String}]
      ELEMENTS = { 'b' => 'b', 'i' => 'i', 's' => 's', 'u' => 'u', 'sub' => 'sub', 'sup' => 'sup', 'tt' => 'code',
                   'a' => 'a', 'span' => 'span' }.freeze

      # @param markup [String] {Protocol::Markup}
      # @return [String] HTML
      def self.html(markup)
        markup.gsub(Protocol::Markup::PIECE) do |piece|
          tag = Protocol::Markup.tag(piece)
          if Protocol::Markup::ENTITIES.include?(piece) then piece
          elsif tag then element(tag)
          else Protocol::Markup.escape(piece)
          end
        end
      end

      # The class a `<span>` attribute becomes: `size="x-large"` is `size-x-large`, `alpha="40%"`
      # is `alpha-40`.
      #
      # @param name [String] the attribute's
      # @param value [String] its value, which {Protocol::Markup::TAGS} held to letters, digits,
      #   `-` and `%`
      # @return [String]
      def self.span_class(name, value) = "#{name}-#{value.delete('%')}"

      # @param tag [Puri::Protocol::Markup::Tag]
      # @return [String]
      def self.element(tag)
        name = ELEMENTS.fetch(tag.name)
        return "</#{name}>" if tag.closing

        case name
        when 'a' then %(<a href="#{tag.attributes.fetch('href')}" rel="noopener noreferrer" target="_blank">)
        when 'span' then %(<span class="#{tag.attributes.map { span_class(*_1) }.join(' ')}">)
        else "<#{name}>"
        end
      end
      private_class_method :element
    end
  end
end
