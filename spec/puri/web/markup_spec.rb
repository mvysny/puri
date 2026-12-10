# frozen_string_literal: true

RSpec.describe Puri::Web::Markup do
  vocabulary = Puri::Protocol::Markup::TAGS
  css = File.read(File.expand_path('../../../web/public/style.css', __dir__))

  it 'maps every tag of the vocabulary, and nothing besides' do
    assert_equal vocabulary.keys.sort, described_class::ELEMENTS.keys.sort
  end

  it 'turns each tag into its element, a span into classes style.css draws' do
    markup = '<b>b</b><i>i</i><s>s</s><u>u</u><sub>1</sub><sup>2</sup><tt>x &lt; y</tt>' \
             '<span size="x-large" weight="bold">H</span><span size="large">h</span><span size="medium">m</span>' \
             '<span alpha="40%">―</span><a href="https://open-meteo.com/">Open-Meteo</a>'
    html = described_class.html(markup)
    assert_equal '<b>b</b><i>i</i><s>s</s><u>u</u><sub>1</sub><sup>2</sup><code>x &lt; y</code>' \
                 '<span class="size-x-large weight-bold">H</span><span class="size-large">h</span>' \
                 '<span class="size-medium">m</span><span class="alpha-40">―</span>' \
                 '<a href="https://open-meteo.com/" rel="noopener noreferrer" target="_blank">Open-Meteo</a>', html
    html.scan(/class="([^"]+)"/).flatten.flat_map(&:split).uniq.each do |name|
      assert_includes css, ".#{name} ", "style.css draws no .#{name}"
    end
  end

  it 'escapes anything outside the vocabulary, so it shows as text' do
    assert_equal '&lt;img src=&quot;https://evil.example/x.png&quot;&gt; &lt;span color=&quot;red&quot;&gt;r</span> ' \
                 'a &amp; b &amp;nbsp; &lt;a href=&quot;http://x/&quot;&gt;x</a>',
                 described_class.html('<img src="https://evil.example/x.png"> <span color="red">r</span> ' \
                                      'a & b &nbsp; <a href="http://x/">x</a>')
  end

  it 'keeps the entities and the line breaks' do
    markup = "&lt;i&gt; &amp; &quot;q&quot; &#39;s&#39;\n\n• next"
    assert_equal markup, described_class.html(markup)
  end
end
