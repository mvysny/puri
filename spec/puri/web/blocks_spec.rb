# frozen_string_literal: true

RSpec.describe Puri::Web::Blocks do
  p = Puri::Protocol
  jumbo = p::Pin.new(label: '1', name: 'Jumbo (mall)', lat: 60.2916, lon: 24.9657, url: 'https://www.openstreetmap.org/way/1')
  shop = p::Pin.new(label: '2', name: 'Vantaan Musiikki', lat: 60.2931, lon: 25.0307, url: 'https://www.openstreetmap.org/node/2')
  home = p::Pin.new(label: nil, name: 'Home', lat: 60.3, lon: 25.0, url: 'https://www.openstreetmap.org/?mlat=60.3')

  it "draws a hand-off as a link into the phone's Mail, or to its event's .ics under the mount" do
    mail = p::Handoff.new(id: 'b7', uri: 'mailto:a@x.com?subject=Hi%20%26%20bye', title: 'Mail to a@x.com: “Hi & bye”')
    assert_equal 'handoff', described_class.kind(mail)
    assert_equal '<a class="handoff" href="mailto:a@x.com?subject=Hi%20%26%20bye">Mail to a@x.com: “Hi &amp; bye”</a>',
                 described_class.html(mail, base: '/puri')
    event = p::Handoff.new(id: 'b8', uri: 'puri:event?title=Dentist&start=2026-07-20', title: 'Add “Dentist”')
    assert_equal '<a class="handoff" href="/puri/event.ics?uri=puri%3Aevent%3Ftitle%3DDentist%26start%3D2026-07-20">' \
                 'Add “Dentist”</a>', described_class.frame(event, base: '/puri')[:html]
    odd = p::Handoff.new(id: 'b9', uri: 'https://evil.example/', title: 'Open <it>')
    assert_equal '<p class="text">Open &lt;it&gt;</p>', described_class.html(odd)
  end

  it 'addresses a block by its id, the same in the page and in a frame' do
    block = p::UserMessage.new(id: 'b1', text: 'avocado <b>?</b>')
    assert_equal '<div class="block user" id="block-b1" data-id="b1">' \
                 '<p class="text">avocado &lt;b&gt;?&lt;/b&gt;</p></div>', described_class.div(block)
    assert_equal({ id: 'b1', kind: 'user', html: '<p class="text">avocado &lt;b&gt;?&lt;/b&gt;</p>' },
                 described_class.frame(block))
  end

  it "draws a reply's prose, code and tables" do
    reply = p::Reply.new(id: 'b2', parts: [p::Prose.new(markup: '<b>cold</b>'), p::Code.new(text: 'x < y'),
                                           p::Table.new(header: ['<i>A</i>', 'B'], rows: [%w[1 2]])])
    assert_equal '<div class="prose"><b>cold</b></div><pre class="code"><code>x &lt; y</code></pre>' \
                 '<div class="table"><table><thead><tr><th><i>A</i></th><th>B</th></tr></thead>' \
                 '<tbody><tr><td>1</td><td>2</td></tr></tbody></table></div>',
                 described_class.html(reply)
  end

  it 'draws a thought as its label, opening onto its paragraphs' do
    thought = p::Thinking.new(id: 'b9', label: 'Thinking for 3 s (4 words)', paragraphs: ['a < b', 'So'], done: false)
    assert_equal 'thinking', described_class.kind(thought)
    assert_equal '<details><summary>Thinking for 3 s (4 words)</summary>' \
                 '<p class="text">a &lt; b</p><p class="text">So</p></details>', described_class.html(thought)
  end

  it 'draws a tool line by its markup when it has one, red when it failed' do
    plain = p::ToolLine.new(id: 'b3', text: '🔍 Searched: "<x>"', error: true)
    assert_equal 'tool error', described_class.kind(plain)
    assert_equal '<p class="line">🔍 Searched: &quot;&lt;x&gt;&quot;</p>', described_class.html(plain)
    credited = p::ToolLine.new(id: 'b4', text: '🌦 Open-Meteo: x', error: false,
                               markup: '🌦 <a href="https://open-meteo.com/">Open-Meteo</a>: x')
    assert_includes described_class.html(credited), '<a href="https://open-meteo.com/" rel="noopener noreferrer"'
  end

  it 'offers a pending confirmation two buttons, and says what became of an answered one' do
    pending = p::Confirmation.new(id: 'b5', question: 'Move “Dentist”?', approve_label: 'Update', destructive: true,
                                  state: 'pending')
    assert_equal 'confirmation pending', described_class.kind(pending)
    assert_equal '<p class="question">Move “Dentist”?</p><div class="actions">' \
                 '<button type="button" class="cancel" data-answer="false">Cancel</button>' \
                 '<button type="button" class="approve destructive" data-answer="true">Update</button></div>',
                 described_class.html(pending)
    assert_equal '<p class="question">Move “Dentist”?</p><p class="outcome">✓ Update</p>',
                 described_class.html(pending.with(state: 'approved'))
    assert_includes described_class.html(pending.with(state: 'cancelled')), '<p class="outcome">Cancelled</p>'
  end

  it "lists a map's pins as links into Apple Maps, as the answer numbers them" do
    map = p::Map.new(id: 'b6', tiles: 'https://tile.example/{z}/{x}/{y}.png', license: '© OpenStreetMap contributors',
                     pins: [jumbo, home], line: [], note: nil)
    html = described_class.html(map)
    assert_includes html, '<a class="pin" href="https://maps.apple.com/place?coordinate=60.2916%2C24.9657&amp;' \
                          'name=Jumbo+%28mall%29" rel="noopener noreferrer" target="_blank">1 · Jumbo (mall)</a>'
    assert_includes html, '>Home</a>'
    assert_includes html, '<p class="license">© OpenStreetMap contributors</p>'
    refute_includes html, 'tile.example'
  end

  it 'gives a route one link, to its directions from its first end to its last, its credits under it' do
    route = p::Map.new(id: 'b7', tiles: 'https://tile.example/{z}/{x}/{y}.png', license: '© OSM', pins: [jumbo, shop],
                       line: [[60.29, 24.97], [60.29, 25.03]],
                       note: 'Route by <a href="https://routing.openstreetmap.de/">FOSSGIS OSRM</a>')
    html = described_class.html(route)
    assert_equal 1, html.scan('<a class="pin').size
    assert_includes html, 'href="https://maps.apple.com/directions?source=60.2916%2C24.9657&amp;' \
                          'destination=60.2931%2C25.0307&amp;mode=driving"'
    assert_includes html, '>1 · Jumbo (mall) → 2 · Vantaan Musiikki</a>'
    assert_includes html, '<p class="note">Route by <a href="https://routing.openstreetmap.de/" rel="noopener'
  end

  it 'draws a notice, red when it is a failure' do
    assert_equal 'notice error', described_class.kind(p::Notice.new(id: 'b8', text: 'No model', error: true))
    assert_equal '<p class="text">Cancelled</p>', described_class.html(p::Notice.new(id: 'b9', text: 'Cancelled',
                                                                                     error: false))
  end
end
