# frozen_string_literal: true

RSpec.describe Puri::Core::ToolWording do
  # @param name [String]
  # @param argument [String]
  # @return [Pikuri::Agent::History::ToolCall]
  def call(name, argument)
    Pikuri::Agent::History::ToolCall.new(id: 't1', name:, arguments: {}, display_name: name, argument:)
  end

  it "links the weather line's credit to Open-Meteo, as its licence asks" do
    line = described_class.line(call('weather', 'Lisbon, 3–6 Dec'), content: 'Weather for …', summary: '4 days')
    assert_equal '🌦 Weather from Open-Meteo: Lisbon, 3–6 Dec', line.text
    assert_equal '🌦 Weather from <a href="https://open-meteo.com/">Open-Meteo</a>: Lisbon, 3–6 Dec', line.markup
  end

  it 'escapes the rest of a linked line, which is the model’s' do
    line = described_class.line(call('weather', 'A&B <i>'), content: 'Error: nothing matches', summary: 'Error: x')
    assert_equal '🌦 Weather from <a href="https://open-meteo.com/">Open-Meteo</a>: A&amp;B &lt;i&gt; — Error: x',
                 line.markup
    assert line.error
  end

  it 'says a draft was drafted when it was offered to the phone, and opened in Thunderbird when not' do
    compose = call('thunderbird_mail_compose', 'jana@example.com')
    assert_equal '✉ Draft opened in Thunderbird: jana@example.com',
                 described_class.line(compose, content: 'Opened…', summary: 'Handed to Thunderbird').text
    assert_equal '✉ Drafted a mail: jana@example.com',
                 described_class.line(compose, content: 'Offered…', summary: 'Offered to the user', offered: true).text
    assert_equal '📅 Drafted an event: Dentist',
                 described_class.line(call('thunderbird_calendar_create', 'Dentist'), content: 'Offered…',
                                                                                      summary: 'x', offered: true).text
  end

  it 'tells a read of the index, which edit and write do not count, from a read of the file' do
    read = ->(name) { described_class.line(call(name, 'Notes/trip.md'), content: '1 …', summary: 'Read 1 line').text }
    assert_equal '📄 Read from index: Notes/trip.md', read.call('fileindex_read')
    assert_equal '📄 Read: Notes/trip.md', read.call('read')
  end

  it 'leaves any other line plain' do
    assert_nil described_class.line(call('route', '1 → 2'), content: 'From: …', summary: '6 km by car').markup
  end
end
