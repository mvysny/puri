# frozen_string_literal: true

RSpec.describe Puri::Protocol::Markup do
  it 'takes every tag, attribute and entity of its vocabulary' do
    markup = '<b>b</b> <i>i</i> <s>s</s> <u>u</u> <sub>1</sub> <sup>2</sup> <tt>x</tt> ' \
             '<a href="https://open-meteo.com/">Open-Meteo</a> <span alpha="40%">―</span> ' \
             "<span size=\"x-large\" weight=\"bold\">H</span>\n• &amp; &lt; &gt; &quot; &#39; \"quoted\""
    assert_empty described_class.outside(markup)
  end

  it 'finds a tag, an attribute or a value it lacks' do
    assert_equal ['<img src="https://x.example/">', '<span color="red">', '<span size="huge">',
                  '<a href="http://x.example/">', '<b class="x">', '</b x="y">',
                  '<span size="large" size="medium">'],
                 described_class.outside('<img src="https://x.example/"> <span color="red">r</span> ' \
                                         '<span size="huge">h</span> <a href="http://x.example/">a</a> ' \
                                         '<b class="x">b</b x="y"> <span size="large" size="medium">m</span>')
  end

  it 'finds what escaping would have written as an entity' do
    assert_equal ['&', '&nbsp;', '&#65;', '>'], described_class.outside('a & b, a&nbsp;b, &#65;, a > b')
    assert_equal ['< b'], described_class.outside('a < b')
  end

  it 'reads a tag of the vocabulary, and nothing else' do
    tag = described_class::Tag
    assert_equal tag.new(name: 'span', attributes: { 'size' => 'large', 'weight' => 'bold' }, closing: false),
                 described_class.tag('<span size="large" weight="bold">')
    assert_equal tag.new(name: 'tt', attributes: {}, closing: true), described_class.tag('</tt>')
    assert_nil described_class.tag('<img src="x">')
    assert_nil described_class.tag('</b x="y">')
  end

  it 'escapes text so that it lies inside, and shows as written' do
    escaped = described_class.escape(%(<img src="x"> & 'quoted'))
    assert_equal '&lt;img src=&quot;x&quot;&gt; &amp; &#39;quoted&#39;', escaped
    assert_empty described_class.outside(escaped)
  end
end
