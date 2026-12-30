# frozen_string_literal: true

require 'yaml'

module Puri
  module Eval
    # What the eval's world says, for one build day: pikuri's demo facts, which `~/Documents` is
    # made from, and `facts.yml` beside this file, which only the mail and the calendar say.
    #
    #   facts = Facts.new(Pikuri::Demo::Facts.new(today: Date.today))
    #   facts.invoice.total          # => 1284.5, pikuri's
    #   facts.bank.new_card_limit    # => 4000, facts.yml's
    #   facts.person(:mira)          # => "Mira Koskinen <mira@lumo-studio.example>"
    #   facts.render('Due on <%= f.day(f.invoice.due) %>.')   # the templates see it as `f`
    class Facts
      # @return [String]
      FILE = File.expand_path('facts.yml', __dir__)

      # @param demo [Pikuri::Demo::Facts]
      def initialize(demo)
        @demo = demo
        @own = demo.class::Node.new(YAML.safe_load_file(FILE))
      end

      # @param offset [Integer] days from the build day
      # @return [String] "18 November 2026"
      def day(offset) = date(offset).strftime('%-d %B %Y')

      # @param weekday [Symbol, String] "thursday"
      # @return [Integer] days from the build day to the next one, 0 when it is one
      def next_weekday(weekday) = (Date::DAYNAMES.map(&:downcase).index(weekday.to_s) - today.wday) % 7

      # @param key [Symbol, String] a key under `people`, or `owner`, the user
      # @return [String] "Name <address>"
      def person(key)
        return ThunderbirdDesktop::Testing::FakeProfile::USER if key.to_s == 'owner'

        found = @own.people[key] or raise ArgumentError, "no person #{key.inspect} in #{FILE}"
        "#{found.name} <#{found.email}>"
      end

      # @param key [Symbol, String]
      # @return [String] the bare address
      def email(key) = person(key)[/<(.+)>/, 1]

      # @param event [Pikuri::Demo::Facts::Node] one of `events` or `invites`
      # @return [Hash{Symbol => Object}] its title, start, finish, all_day and location, as
      #   `FakeProfile#event` and `IcsEvent.build` take them
      def event(event)
        raw = event.to_h
        day = date(first_day(raw))
        all_day = raw.fetch('all_day', false)
        { title: raw['summary'], start: at(day, raw.fetch('from', '00:00')),
          finish: (at(day, raw['to']) unless all_day), all_day:, location: raw['location'] }
      end

      # @param date [Date]
      # @param hhmm [String] "08:15"
      # @return [Time] that local time
      def at(date, hhmm) = Time.local(date.year, date.month, date.day, *hhmm.split(':').map { Integer(_1, 10) })

      # @param text [String] ERB, with this object as `f`
      # @return [String]
      def render(text)
        f = self
        ERB.new(text, trim_mode: '-').result(binding)
      end

      # @return [Object] `facts.yml`'s, else pikuri's
      def method_missing(name, ...)
        return @own.public_send(name, ...) if @own.respond_to?(name)

        @demo.respond_to?(name) ? @demo.public_send(name, ...) : super
      end

      # @return [Boolean]
      def respond_to_missing?(name, include_private = false)
        @own.respond_to?(name) || @demo.respond_to?(name) || super
      end

      private

      # @param raw [Hash{String => Object}] an event
      # @return [Integer] days from the build day to its first day; a monthly series starts on its
      #   last such day
      def first_day(raw)
        return next_weekday(raw['weekday']) if raw['weekday']
        return raw['day'] if raw['day']

        start = Date.new(today.year, today.month, raw.fetch('monthday'))
        ((start > today ? start.prev_month : start) - today).to_i
      end
    end
  end
end
