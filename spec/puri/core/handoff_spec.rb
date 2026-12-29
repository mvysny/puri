# frozen_string_literal: true

RSpec.describe Puri::Core::Handoff do
  drafts = Pikuri::Thunderbird::Handoff

  around do |example|
    tz = ENV.fetch('TZ', nil)
    log = Pikuri.log_io
    ENV['TZ'] = 'Europe/Helsinki'
    Pikuri.log_io = StringIO.new
    example.run
  ensure
    ENV['TZ'] = tz
    Pikuri.log_io = log
  end

  let(:reply) do
    drafts::Mail.new(from: Pikuri::Thunderbird::Accounts::Identity.new(email: 'me@example.com', name: 'Me'),
                     to: ['mira@lumo.example'], cc: ['ilse@example.com'], subject: 'Re: Plans',
                     body: "Thursday works.\n\n> Thursday?",
                     thread: ['plan-1@lumo.example', 'bad id', 'plan-3@lumo.example'])
  end

  # @param extra [Hash{String => String}] what the offer saved
  # @return [String, nil] the button's title
  def title(extra) = described_class.block(extra)&.title

  it 'offers a new mail as its mailto:, every value encoded, titled with every recipient and the subject' do
    offer = described_class::OFFER
    refute offer.opens_thunderbird?
    extra = offer.mail(drafts::Mail.new(to: ['jana@example.com'], bcc: ['me@example.com'], subject: 'Call & plans',
                                        body: "Hi?\nFriday"))
    assert_equal({ 'handoff' => 'mailto:jana@example.com?bcc=me@example.com&subject=Call%20%26%20plans&' \
                                'body=Hi%3F%0AFriday' }, extra)
    assert_equal 'Mail to jana@example.com, bcc me@example.com: “Call & plans”',
                 described_class.block(extra).title
    assert_equal Puri::Protocol::Handoff.new(id: nil, uri: extra['handoff'], title: title(extra)),
                 described_class.block(extra)
  end

  it 'offers a reply threaded to the mail it answers, from the address it reached, a bad id dropped' do
    extra = described_class::OFFER.mail(reply)
    uri = extra['handoff']
    assert uri.start_with?('mailto:mira@lumo.example?cc=ilse@example.com&subject=Re%3A%20Plans&body=Thursday')
    assert uri.end_with?('&In-Reply-To=%3Cplan-3@lumo.example%3E' \
                         '&References=%3Cplan-1@lumo.example%3E%20%3Cplan-3@lumo.example%3E&from=me@example.com')
    assert_equal 'Reply to mira@lumo.example, cc ilse@example.com: “Re: Plans”', title(extra)
  end

  it 'offers an event as a puri:event, titled with its day and hours' do
    extra = described_class::OFFER.event(drafts::Event.new(title: 'Dentist', start: Time.new(2026, 7, 20, 14),
                                                           location: 'Room 3'))
    assert_equal({ 'handoff' => 'puri:event?title=Dentist&start=2026-07-20T14%3A00%3A00%2B03%3A00&location=Room%203' },
                 extra)
    assert_equal 'Add “Dentist”: Mon 20 Jul 2026, 14:00–15:00', title(extra)
  end

  it "names an event's zone when it isn't the box's, and spells out the days of an all-day one" do
    tokyo = drafts::Event.new(title: 'Call', start: Time.new(2026, 7, 20, 9, 0, 0, '+09:00'),
                              finish: Time.new(2026, 7, 21, 1, 0, 0, '+09:00'))
    assert_equal 'Add “Call”: Mon 20 Jul 2026, 09:00 – Tue 21 Jul 2026, 01:00 (+09:00)',
                 title(described_class::OFFER.event(tokyo))
    trip = drafts::Event.new(title: 'Trip', start: Time.new(2026, 7, 20), finish: Time.new(2026, 7, 22), all_day: true)
    extra = described_class::OFFER.event(trip)
    assert_equal 'puri:event?title=Trip&start=2026-07-20&end=2026-07-22&all_day=true', extra['handoff']
    assert_equal 'Add “Trip”: Mon 20 Jul 2026 – Wed 22 Jul 2026', title(extra)
  end

  it 'keeps a title on one line and shows its hidden characters, so no draft passes for another' do
    event = drafts::Event.new(title: "Dentist”: Fri 1 Jan 2027, 09:00\n\n\u202eMail", start: Time.new(2026, 7, 20, 14))
    assert_equal 'Add “Dentist”: Fri 1 Jan 2027, 09:00 \u{202e}Mail”: Mon 20 Jul 2026, 14:00–15:00',
                 title(described_class::OFFER.event(event))
    assert_equal 'Mail to jana@example.com: “Hi there”',
                 described_class.block('handoff' => 'mailto:jana@example.com?subject=Hi%0A%0Athere').title
  end

  it "writes a puri:event's calendar file, an end at its start dropped, as a phone's calendar refuses it" do
    ics = described_class.ics('puri:event?title=Dentist&start=2026-07-20T14%3A00%3A00%2B03%3A00' \
                              '&end=2026-07-20T14%3A00%3A00%2B03%3A00&description=a%2C%20b')
    assert_match(/^SUMMARY:Dentist\r$/, ics)
    assert_match(/^DTSTART:20260720T110000Z\r$/, ics)
    assert_match(/^DTEND:20260720T120000Z\r$/, ics)
    assert_match(/^DESCRIPTION:a\\, b\r$/, ics)
    all_day = described_class.ics('puri:event?title=x&start=2026-07-20&all_day=true')
    assert_match(/^DTSTART;VALUE=DATE:20260720\r$/, all_day)
  end

  it 'refuses a calendar file for anything but a puri:event with a title and a start' do
    ['mailto:a@x.com', 'puri:event?title=x', 'puri:event?start=2026-07-20T14%3A00%3A00Z',
     'puri:event?title=x&start=soon'].each do |uri|
      assert_raises(ArgumentError, uri) { described_class.ics(uri) }
    end
  end

  it 'spells out a recipient however the URI names it, and draws no button for a URI outside the vocabulary' do
    assert_equal 'Mail to a@x.com, b@x.com, cc c@x.com, d@x.com',
                 title('handoff' => 'mailto:a@x.com?to=b@x.com&cc=c@x.com&CC=d@x.com')
    assert_equal 'Mail with no recipient yet: “Hi”', title('handoff' => 'mailto:?subject=Hi')
    ['mailto:a@x.com?attach=%2Fetc%2Fpasswd', 'mailto:a@x.com?subject=a&subject=b', 'https://evil.example/?q=1',
     'puri:music?artist=x', 'mailto:a@x.com?subject=%zz'].each do |uri|
      assert_nil title('handoff' => uri), uri
    end
    assert_nil described_class.block({})
    assert_nil described_class.block('handoff' => 42)
    refute_includes Pikuri.log_io.string, 'evil', 'a log line carries nothing the model wrote'
  end
end
