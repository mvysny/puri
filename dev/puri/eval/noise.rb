# frozen_string_literal: true

module Puri
  module Eval
    # The everyday mail around the scenes of `mail.yml`, one a day, so a search has something to rank
    # past. The same mails on every build, but for their dates.
    #
    #   Noise.new(facts).each { |mail| fake.mail(**mail) }
    class Noise
      include Enumerable

      # @return [Integer]
      COUNT = 120

      # @return [Array<Array(String, String, String)>] sender, subject and body, `%<n>d` counting up
      KINDS = [
        ['Novak CI <ci@builds.novak.example>', '[novak/site] Build #%<n>d passed (main)',
         "Build #%<n>d on main passed: 214 specs, 0 failures.\n"],
        ['Parcel Tracker <noreply@parcel-tracker.example>', 'Your parcel JJFI%<n>d has arrived',
         "Your parcel JJFI%<n>d is at the pickup point: K-Market Kamppi, open 7-23.\n"],
        ['Sauna Builders Digest <digest@sauna-digest.example>', 'Sauna Builders Digest #%<n>d',
         "This issue: choosing stones, heat shields compared, and benches that last.\n"],
        ['Kahvila Kuu <receipts@kahvila-kuu.example>', 'Your receipt from Kahvila Kuu',
         "Receipt %<n>d. Oat latte and a cardamom bun: EUR 7.40. Paid by card.\n"],
        ['Northwind Bank <noreply@northwind-bank.example>', 'Your account statement %<n>d is ready',
         "Dear Alex Novak,\n\nyour account statement %<n>d is ready in online banking.\n\nNorthwind Bank\n"]
      ].freeze

      # @param facts [Puri::Eval::Facts]
      def initialize(facts)
        @facts = facts
      end

      # @yieldparam mail [Hash{Symbol => Object}] what `FakeProfile#mail` takes
      # @yieldreturn [void]
      # @return [void]
      def each
        COUNT.times do |i|
          from, *texts = KINDS.fetch(i % KINDS.size)
          subject, body = texts.map { format(_1, n: 1000 + COUNT - i) }
          yield({ from:, subject:, body:, date: @facts.at(@facts.date(-1 - i), format('%02d:15', 6 + (i % 16))) })
        end
      end
    end
  end
end
