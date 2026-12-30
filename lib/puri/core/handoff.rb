# frozen_string_literal: true

require 'date'
require 'time'
require 'uri'

module Puri
  module Core
    # A draft offered to the user as a button, a {Protocol::Handoff}'s URI. pikuri-thunderbird hands
    # it to {OFFER}, which saves the URI with the tool's result, and Core draws the button from
    # that, live and replayed alike:
    #
    #   extra = Handoff::OFFER.mail(draft)   # => { "handoff" => "mailto:mira@lumo.example?subject=Re%3A%20Plans&…" }
    #   Handoff.block(extra)                 # => Protocol::Handoff, title "Reply to mira@lumo.example: “Re: Plans”"
    #   Handoff.ics(uri)                     # a puri:event's calendar file, for Backend#event_file
    #   Handoff.file(uri)                    # => [".eml bytes", "eml"], what {Outbox} stages for Desktop
    #
    # The title is worded from the URI each time and never saved, so a hand-edited history or a
    # bug can't put a harmless title on another draft, and an old conversation gets today's
    # wording. A URI outside the vocabulary draws no button.
    module Handoff
      # @return [String] the key of a tool result's `extra` that holds the URI
      KEY = 'handoff'

      # @return [Hash{String => Symbol}] the `mailto:` fields a URI may carry, by lowercase name:
      #   recipients, which may repeat, or a single value
      MAIL_FIELDS = { 'to' => :recipients, 'cc' => :recipients, 'bcc' => :recipients, 'subject' => :one,
                      'body' => :one, 'in-reply-to' => :one, 'references' => :one, 'from' => :one }.freeze

      # @return [Hash{String => Symbol}] the `puri:event` fields
      EVENT_FIELDS = %w[title start end all_day location description].to_h { [_1, :one] }.freeze

      # What pikuri-thunderbird hands a draft to: it opens nothing, and the tools tell the model the
      # draft was offered.
      #
      # Immutable.
      class Offer
        # @return [Boolean] false: the draft is offered to the user's own app
        def opens_thunderbird? = false

        # @param draft [Pikuri::Thunderbird::Handoff::Mail]
        # @return [Hash{String => String}] the tool result's `extra`: its `mailto:` under {KEY}
        def mail(draft) = { KEY => Handoff.mail_uri(draft) }

        # @param draft [Pikuri::Thunderbird::Handoff::Event]
        # @return [Hash{String => String}] the tool result's `extra`: its `puri:event` under {KEY}
        def event(draft) = { KEY => Handoff.event_uri(draft) }
      end

      # @return [Puri::Core::Handoff::Offer]
      OFFER = Offer.new.freeze

      # @return [Logger]
      LOGGER = Pikuri.logger_for('Handoff')

      # A mail's `mailto:`, a reply's with its thread and the address it should leave from:
      #
      #   Handoff.mail_uri(reply)
      #   # => "mailto:mira@lumo.example?subject=Re%3A%20Plans&body=Thursday…
      #   #     &In-Reply-To=%3Cplan-3@…%3E&References=…&from=me@example.com"
      #
      # @param draft [Pikuri::Thunderbird::Handoff::Mail]
      # @return [String]
      # @raise [ThunderbirdDesktop::InvalidAddress] for a recipient that isn't one bare address, which
      #   the tool tells the model
      def self.mail_uri(draft)
        uri = ThunderbirdDesktop::MailtoUri.build(to: draft.to, cc: draft.cc, bcc: draft.bcc,
                                                  subject: draft.subject, body: draft.body)
        return uri unless draft.reply?

        # Only well-formed ones, and not too many: the draft let no other in.
        ids = draft.thread.map { "<#{_1}>" }
        fields = { 'In-Reply-To' => ids.last, 'References' => ids.join(' '), 'from' => draft.from&.email }.compact
        "#{uri}#{uri.include?('?') ? '&' : '?'}" \
          "#{fields.map { |name, value| "#{name}=#{ThunderbirdDesktop::MailtoUri.encode(value)}" }.join('&')}"
      end

      # An event's `puri:event`:
      #
      #   Handoff.event_uri(dentist)
      #   # => "puri:event?title=Dentist&start=2026-07-20T14%3A00%3A00%2B03%3A00&location=Room%203"
      #
      # @param draft [Pikuri::Thunderbird::Handoff::Event]
      # @return [String]
      def self.event_uri(draft)
        stamp = ->(time) { draft.all_day ? time.strftime('%F') : time.iso8601 }
        fields = { 'title' => draft.title, 'start' => stamp.call(draft.start),
                   'end' => draft.finish && stamp.call(draft.finish), 'all_day' => ('true' if draft.all_day),
                   'location' => draft.location, 'description' => draft.description }
        query = fields.reject { _2.to_s.empty? }.map { |name, value| "#{name}=#{URI.encode_uri_component(value)}" }
        "puri:event?#{query.join('&')}"
      end

      # @param extra [Hash{String => Object}] a tool result's, live or saved
      # @return [Puri::Protocol::Handoff, nil] the button for the URI under {KEY}, its id nil; nil
      #   for none, or one Core can't word
      def self.block(extra)
        uri = extra[KEY]
        return unless uri.is_a?(String)

        title = title(uri)
        return Protocol::Handoff.new(id: nil, uri:, title:) if title

        LOGGER.warn('a hand-off whose URI is outside the vocabulary: no button')
        nil
      end

      # @param uri [String] a `puri:event`
      # @return [String] its calendar file: iCalendar text, every field escaped (thunderbird_desktop's IcsEvent)
      # @raise [ArgumentError] for a URI that isn't a `puri:event` with a title and a start
      def self.ics(uri) = ThunderbirdDesktop::IcsEvent.build(**event(uri).to_h)

      # The file that opens a draft in an app on the box. A reply is an `.eml`, not its `mailto:`,
      # which Thunderbird opens from the default identity and with the quote broken (pikuri's
      # Handoff).
      #
      # @param uri [String] a {Protocol::Handoff}'s
      # @return [Array(String, String), nil] its bytes and its extension; nil for a new mail, whose
      #   `mailto:` opens as it is
      # @raise [ArgumentError] for a URI outside the vocabulary, or a reply to what isn't an address,
      #   as an old conversation may hold
      def self.file(uri)
        return [ics(uri), 'ics'] unless uri.start_with?('mailto:')

        fields = mail(uri)
        return unless reply?(fields)

        # The address alone: Thunderbird finds the identity by it, and puts in the name.
        from = fields['from'] && ThunderbirdDesktop::Accounts::Identity.new(email: fields['from'], name: '')
        thread = fields.values_at('references', 'in-reply-to').join(' ').scan(/<([^<>]*)>/).flatten
        [ThunderbirdDesktop::ReplyDraft.build(from:, to: addresses(fields['to']), cc: addresses(fields['cc']),
                                              subject: fields['subject'], thread:, body: fields['body'].to_s), 'eml']
      rescue ThunderbirdDesktop::InvalidAddress => e
        raise ArgumentError, e.message
      end

      # @param uri [String]
      # @return [String, nil] what a tap does, every recipient spelled out, on one line and safe to
      #   show, as the model wrote parts of it; nil outside the vocabulary
      def self.title(uri)
        title = if uri.start_with?('mailto:')
                  mail_title(mail(uri))
                elsif uri.start_with?('puri:event?')
                  event_title(event(uri))
                end
        title && Pikuri::Sanitizer.sanitize(Pikuri::Tool.one_line(title)).text
      rescue ArgumentError
        nil
      end

      # @param uri [String] a `mailto:`
      # @return [Hash{String => String}] its {MAIL_FIELDS}, decoded, recipients joined by commas
      # @raise [ArgumentError] for a URI outside the vocabulary
      def self.mail(uri) = fields(uri.delete_prefix('mailto:'), MAIL_FIELDS, path: 'to')

      # @param uri [String] a `puri:event`
      # @return [Pikuri::Thunderbird::Handoff::Event] what it says; an `end` before its `start`
      #   dropped, since a phone's calendar refuses an event that ends as it starts
      # @raise [ArgumentError] for a URI that isn't a `puri:event` with a title and a start
      def self.event(uri)
        raise ArgumentError, 'not a puri:event' unless uri.start_with?('puri:event?')

        fields = fields(uri.delete_prefix('puri:event'), EVENT_FIELDS)
        title, start = fields.values_at('title', 'start')
        raise ArgumentError, 'a puri:event needs a title and a start' if title.to_s.empty? || start.to_s.empty?

        all_day = fields['all_day'] == 'true'
        start = time(start, all_day)
        finish = fields['end'] && time(fields['end'], all_day)
        finish = nil if finish && (all_day ? finish < start : finish <= start)
        Pikuri::Thunderbird::Handoff::Event.new(title:, start:, finish:, all_day:, location: fields['location'],
                                                description: fields['description'])
      end

      # @param rest [String] the URI past its scheme: a `mailto:`'s recipients, then the query
      # @param known [Hash{String => Symbol}] the fields it may carry
      # @param path [String, nil] the field the part before `?` adds to
      # @return [Hash{String => String}] each field decoded, by lowercase name; recipients joined
      #   by commas, whichever of the path or a repeat brought them
      # @raise [ArgumentError] for a field outside `known`, or a single one given twice
      def self.fields(rest, known, path: nil)
        head, query = rest.split('?', 2)
        pairs = query.to_s.split('&').map { _1.split('=', 2).map { |part| URI.decode_uri_component(part.to_s) } }
        pairs.unshift([path, URI.decode_uri_component(head)]) if path && !head.empty?
        pairs.each_with_object({}) do |(name, value), fields|
          name = name.downcase
          case known[name]
          when :recipients then fields[name] = [fields[name], value].compact.join(',')
          when :one
            raise ArgumentError, "#{name} twice" if fields.key?(name)

            fields[name] = value
          else raise ArgumentError, "a field outside the vocabulary: #{name}"
          end
        end
      end

      # @param value [String] ISO 8601: a date when `all_day`, else a time with its offset
      # @param all_day [Boolean]
      # @return [Time] a date at local midnight, as thunderbird_desktop's IcsEvent reads an all-day one
      # @raise [ArgumentError] for a value that isn't one
      def self.time(value, all_day)
        return Time.iso8601(value) unless all_day

        date = Date.iso8601(value)
        Time.new(date.year, date.month, date.day)
      end

      # @param fields [Hash{String => String}]
      # @return [String] "Reply to mira@lumo.example, cc ilse@example.com: “Re: Plans”"
      def self.mail_title(fields)
        recipients = %w[to cc bcc].filter_map do |name|
          list = addresses(fields[name])
          "#{name == 'to' ? '' : "#{name} "}#{list.join(', ')}" unless list.empty?
        end
        verb = reply?(fields) ? 'Reply' : 'Mail'
        whom = recipients.empty? ? "#{verb} with no recipient yet" : "#{verb} to #{recipients.join(', ')}"
        subject = fields['subject'].to_s.strip
        subject.empty? ? whom : "#{whom}: “#{subject}”"
      end

      # @param fields [Hash{String => String}]
      # @return [Boolean] whether the mail answers another
      def self.reply?(fields) = fields.key?('in-reply-to') || fields.key?('references')

      # @param list [String, nil] recipients joined by commas
      # @return [Array<String>]
      def self.addresses(list) = list.to_s.split(',').map(&:strip).reject(&:empty?)

      # @param event [Pikuri::Thunderbird::Handoff::Event]
      # @return [String] "Add “Dentist”: Mon 20 Jul 2026, 14:00–15:00"
      def self.event_title(event)
        "Add “#{event.title.strip}”: #{event.all_day ? days(event) : hours(event)}"
      end

      # @param event [Pikuri::Thunderbird::Handoff::Event] an all-day one
      # @return [String] "Mon 20 Jul 2026", or "Mon 20 Jul 2026 – Wed 22 Jul 2026"
      def self.days(event)
        first = event.start.strftime('%a %-d %b %Y')
        last = event.finish&.strftime('%a %-d %b %Y')
        last.nil? || last == first ? first : "#{first} – #{last}"
      end

      # @param event [Pikuri::Thunderbird::Handoff::Event] a timed one
      # @return [String] "Mon 20 Jul 2026, 14:00–15:00", the zone named when it isn't the box's
      def self.hours(event)
        start = event.start
        finish = (event.finish || (start + 3600)).getlocal(start.utc_offset)
        span = start.strftime('%a %-d %b %Y, %H:%M')
        span += finish.to_date == start.to_date ? finish.strftime('–%H:%M') : finish.strftime(' – %a %-d %b %Y, %H:%M')
        start.utc_offset == start.getlocal.utc_offset ? span : "#{span} (#{start.strftime('%:z')})"
      end

      private_class_method :fields, :time, :mail_title, :reply?, :addresses, :event_title, :days, :hours
    end
  end
end
