# frozen_string_literal: true

require 'cgi/escape'

module Puri
  module Protocol
    # The markup of a {Prose}, a {Table}'s cells, a {ToolLine#markup} and a {Map#note}: a few of
    # Pango's tags, which Desktop draws as is and another client translates tag by tag.
    #
    #   "<span size=\"x-large\" weight=\"bold\">Avocados</span>\n\n• keep <b>cold</b>, &lt; 4 °C"
    #
    # Every character the model wrote is {escape}d, and the bullets and line breaks are text. An
    # `<a href>` is Core's own credit to a data source: a link the model wrote keeps only its text.
    module Markup
      # Each tag, by name, with the attributes it takes, and the values each may hold.
      #
      # @return [Hash{String => Hash{String => Regexp}}]
      TAGS = {
        'b' => {}, 'i' => {}, 's' => {}, 'u' => {}, 'sub' => {}, 'sup' => {}, 'tt' => {},
        'a' => { 'href' => %r{\Ahttps://[^\s"<>]+\z} },
        'span' => { 'alpha' => /\A40%\z/, 'size' => /\A(?:x-large|large|medium)\z/, 'weight' => /\Abold\z/ }
      }.freeze

      # What {escape} writes, the only entities markup holds.
      #
      # @return [Array<String>]
      ENTITIES = %w[&amp; &lt; &gt; &quot; &#39;].freeze

      # A piece of markup that isn't plain text: a tag, an entity, or a stray `<`, `>` or `&`.
      #
      # @return [Regexp]
      PIECE = /<[^<>]*>?|&[^&;<>\s]*;?|>/

      # One tag, its name and its attributes.
      #
      # @return [Regexp]
      TAG = %r{\A<(/?)([a-z]+)((?:\s+[a-z-]+="[^"]*")*)\s*>\z}

      # A tag of {TAGS}, as {tag} reads it.
      #
      #   Markup.tag('<span size="large">')   # => Tag(name: 'span', attributes: { 'size' => 'large' }, closing: false)
      #
      # @!attribute [r] name
      #   @return [String] a key of {TAGS}
      # @!attribute [r] attributes
      #   @return [Hash{String => String}] each as written, escaped; empty for a closing tag
      # @!attribute [r] closing
      #   @return [Boolean] whether it is `</name>`
      class Tag < Data.define(:name, :attributes, :closing); end

      # @param text [String] what the model wrote, or anything else that isn't markup
      # @return [String] `text` as markup, which shows it as it is
      def self.escape(text) = CGI.escapeHTML(text.to_s)

      # What of `markup` lies outside {TAGS}: an unknown tag, an attribute or a value its tag
      # doesn't take, an entity {escape} doesn't write, a stray `<`, `>` or `&`.
      #
      #   Markup.outside('<b>x</b> &amp; <span size="large">y</span>')   # => []
      #   Markup.outside('<img src="y"> <span color="red">z</span> a & b')
      #   # => ['<img src="y">', '<span color="red">', '&']
      #
      # @param markup [String]
      # @return [Array<String>] each offending piece as written, in order
      def self.outside(markup)
        markup.to_enum(:scan, PIECE).filter_map do
          piece = Regexp.last_match(0)
          piece unless ENTITIES.include?(piece) || tag(piece)
        end
      end

      # @param piece [String] a {PIECE}
      # @return [Puri::Protocol::Markup::Tag, nil] the tag it is; nil for anything outside {TAGS}
      def self.tag(piece)
        closing, name, attributes = TAG.match(piece)&.captures
        allowed = TAGS[name.to_s] or return nil
        pairs = attributes.to_s.scan(/([a-z-]+)="([^"]*)"/)
        return (Tag.new(name:, attributes: {}, closing: true) if pairs.empty?) if closing == '/'
        return nil unless pairs.map(&:first).uniq.size == pairs.size
        return nil unless pairs.all? { |key, value| allowed[key]&.match?(value) }

        Tag.new(name:, attributes: pairs.to_h, closing: false)
      end
    end
  end
end
