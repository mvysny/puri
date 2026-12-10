# frozen_string_literal: true

require 'cgi/escape'
require 'uri'

module Puri
  module Web
    # A transcript block as HTML, the same for the page {App} renders and for the frame
    # {Feed} streams, so a streamed block looks like a reloaded one:
    #
    #   Blocks.div(UserMessage.new(id: 'b1', text: 'avocado?'))
    #   # => '<div class="block user" id="block-b1" data-id="b1"><p class="text">avocado?</p></div>'
    #   Blocks.frame(block)   # => { id: 'b1', kind: 'user', html: '<p class="text">avocado?</p>' }
    #
    # A {Protocol::Map} is no map but a list, each pin a link into Apple Maps at its
    # coordinate, a route one link to its directions: the phone's own Maps is the better map,
    # and a map in a scrolling transcript fights the finger.
    module Blocks
      # What an answered {Protocol::Confirmation} says in place of its buttons, by state; `%s` is
      # its approve label.
      #
      # @return [Hash{String => String}]
      OUTCOMES = { 'approved' => '✓ %s', 'rejected' => 'Cancelled', 'redirected' => 'Changed, see below',
                   'cancelled' => 'Cancelled' }.freeze

      # @return [String] where a pin opens, Apple's unified Maps URL (iOS 18.4 on)
      PLACE_URL = 'https://maps.apple.com/place'

      # @return [String] where a route opens
      DIRECTIONS_URL = 'https://maps.apple.com/directions'

      # @param block [Puri::Protocol::Block]
      # @return [String] its element, addressed by its id
      def self.div(block)
        id = escape(block.id)
        %(<div class="block #{kind(block)}" id="block-#{id}" data-id="#{id}">#{html(block)}</div>)
      end

      # @param block [Puri::Protocol::Block]
      # @return [Hash{Symbol => String}] `id`, `kind` and `html`, what a `block` frame carries
      def self.frame(block) = { id: block.id, kind: kind(block), html: html(block) }

      # @param block [Puri::Protocol::Block]
      # @return [String] its element's classes past `block`, which `style.css` draws by
      def self.kind(block)
        case block
        when Protocol::UserMessage then 'user'
        when Protocol::Thinking then 'thinking'
        when Protocol::Reply then 'reply'
        when Protocol::ToolLine then block.error ? 'tool error' : 'tool'
        when Protocol::Confirmation then block.pending? ? 'confirmation pending' : 'confirmation'
        when Protocol::Notice then block.error ? 'notice error' : 'notice'
        when Protocol::Map then 'map'
        else raise ArgumentError, "not a transcript block: #{block.inspect}"
        end
      end

      # @param block [Puri::Protocol::Block]
      # @return [String] its element's content
      def self.html(block)
        case block
        when Protocol::UserMessage then %(<p class="text">#{escape(block.text)}</p>)
        when Protocol::Thinking then thinking(block)
        when Protocol::Reply then block.parts.map { part(_1) }.join
        when Protocol::ToolLine
          %(<p class="line">#{block.markup ? Markup.html(block.markup) : escape(block.text)}</p>)
        when Protocol::Confirmation then confirmation(block)
        when Protocol::Notice then %(<p class="text">#{escape(block.text)}</p>)
        when Protocol::Map then map(block)
        else raise ArgumentError, "not a transcript block: #{block.inspect}"
        end
      end

      # @param part [Puri::Protocol::Prose, Puri::Protocol::Code, Puri::Protocol::Table]
      # @return [String]
      def self.part(part)
        case part
        when Protocol::Prose then %(<div class="prose">#{Markup.html(part.markup)}</div>)
        when Protocol::Code then %(<pre class="code"><code>#{escape(part.text)}</code></pre>)
        when Protocol::Table then table(part)
        else raise ArgumentError, "not a reply part: #{part.inspect}"
        end
      end
      private_class_method :part

      # @param table [Puri::Protocol::Table]
      # @return [String] in a box of its own, which scrolls sideways when the table is too wide
      def self.table(table)
        head = table.header.map { "<th>#{Markup.html(_1)}</th>" }.join
        rows = table.rows.map { |row| "<tr>#{row.map { "<td>#{Markup.html(_1)}</td>" }.join}</tr>" }.join
        %(<div class="table"><table><thead><tr>#{head}</tr></thead><tbody>#{rows}</tbody></table></div>)
      end
      private_class_method :table

      # @param block [Puri::Protocol::Thinking]
      # @return [String] its label, opening onto its paragraphs; `transcript.js` keeps it open
      #   across a refill
      def self.thinking(block)
        paragraphs = block.paragraphs.map { %(<p class="text">#{escape(_1)}</p>) }.join
        %(<details><summary>#{escape(block.label)}</summary>#{paragraphs}</details>)
      end
      private_class_method :thinking

      # @param block [Puri::Protocol::Confirmation]
      # @return [String] the question, then its two buttons while it waits, or what became of it
      def self.confirmation(block)
        question = %(<p class="question">#{escape(block.question)}</p>)
        unless block.pending?
          outcome = format(OUTCOMES.fetch(block.state, block.state), block.approve_label)
          return %(#{question}<p class="outcome">#{escape(outcome)}</p>)
        end

        approve = block.destructive ? 'approve destructive' : 'approve'
        %(#{question}<div class="actions"><button type="button" class="cancel" data-answer="false">Cancel</button>) +
          %(<button type="button" class="#{approve}" data-answer="true">#{escape(block.approve_label)}</button></div>)
      end
      private_class_method :confirmation

      # @param block [Puri::Protocol::Map]
      # @return [String] a link per pin, or one for a route; its license and note under them
      def self.map(block)
        links = if block.line.empty? || block.pins.size < 2
                  block.pins.map { link(place_url(_1), pin_name(_1)) }
                else
                  from, to = block.pins.values_at(0, -1)
                  [link(directions_url(from, to), "#{pin_name(from)} → #{pin_name(to)}", route: true)]
                end
        note = block.note && %(<p class="note">#{Markup.html(block.note)}</p>)
        %(<ul class="pins">#{links.map { "<li>#{_1}</li>" }.join}</ul>) +
          %(<p class="license">#{escape(block.license)}</p>#{note})
      end
      private_class_method :map

      # @param pin [Puri::Protocol::Pin]
      # @return [String] as the answer numbers it, "1 · Jumbo (mall)"; a search's starting point by
      #   name alone
      def self.pin_name(pin) = pin.label ? "#{pin.label} · #{pin.name}" : pin.name
      private_class_method :pin_name

      # @param pin [Puri::Protocol::Pin]
      # @return [String] the pin, its name on Apple Maps' place card
      def self.place_url(pin)
        "#{PLACE_URL}?#{URI.encode_www_form(coordinate: "#{pin.lat},#{pin.lon}", name: pin.name)}"
      end
      private_class_method :place_url

      # @param from [Puri::Protocol::Pin]
      # @param to [Puri::Protocol::Pin]
      # @return [String] Apple Maps' driving directions, which it computes anew
      def self.directions_url(from, to)
        query = URI.encode_www_form(source: "#{from.lat},#{from.lon}", destination: "#{to.lat},#{to.lon}",
                                    mode: 'driving')
        "#{DIRECTIONS_URL}?#{query}"
      end
      private_class_method :directions_url

      # @param url [String]
      # @param text [String]
      # @param route [Boolean]
      # @return [String]
      def self.link(url, text, route: false)
        %(<a class="#{route ? 'pin route' : 'pin'}" href="#{escape(url)}" rel="noopener noreferrer" ) +
          %(target="_blank">#{escape(text)}</a>)
      end
      private_class_method :link

      # @param text [String]
      # @return [String] HTML that shows it as it is
      def self.escape(text) = CGI.escapeHTML(text.to_s)
      private_class_method :escape
    end
  end
end
