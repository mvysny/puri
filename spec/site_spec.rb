# frozen_string_literal: true

require 'spec_helper'
require 'cgi'
require 'fileutils'
require 'json'
require 'tmpdir'
require 'yaml'

# docs/, the web page at puri-ai.de: hand-written pages with no site generator, so what they share
# is checked here rather than generated. Read as text, since the markup is regular.
RSpec.describe 'the web page' do
  docs = File.expand_path('../docs', __dir__)
  pages = Dir[File.join(docs, '*.html')].sort.to_h { [File.basename(_1), File.read(_1)] }

  # @param html [String]
  # @param tag [String]
  # @return [String] the page's first such element, whole
  def element(html, tag) = html[%r{<#{tag}[ >].*?</#{tag}>}m] || raise("no <#{tag}>")

  # @param html [String]
  # @return [Array<String>] the text of each command in its terminals, `&amp;` and all
  def commands(html) = html.scan(%r{<span class="cmd">(.*?)</span>}m).flatten

  it 'gives every page the same header and footer, but for which page the menu marks' do
    assert_operator pages.size, :>=, 2
    %w[header footer].each do |tag|
      shared = pages.values.map { element(_1, tag).sub(' aria-current="page"', '') }
      assert_equal 1, shared.uniq.size, "the pages' <#{tag}>s differ"
    end
  end

  it "lists every page in the header's menu, and marks the one it's on" do
    pages.each do |name, html|
      menu = html[%r{<nav class="menu".*?</nav>}m]
      hrefs = menu.scan(/<a href="([^"]+)"/).flatten.map { _1 == './' ? 'index.html' : _1 }
      assert_equal pages.keys, hrefs.sort, "#{name}'s menu"
      current = menu.scan(/<a href="([^"]+)" aria-current="page"/).flatten
      assert_equal [name == 'index.html' ? './' : name], current, "#{name}'s menu marks another page"
    end
  end

  it 'names on tools.html every tool Puri wires, each with the line its call shows' do
    page = pages.fetch('tools.html').gsub('<wbr>', '')
    rows = page.scan(%r{<td><code>([a-z_]+)</code><span class="shows">(.*?)</span></td>})
    wordings = Puri::Core::ToolWording::WORDINGS
    assert_equal (wordings.keys + %w[web_search web_read_cached]).sort, rows.map(&:first).sort
    rows.each do |name, shows|
      assert_equal wordings[name].line, CGI.unescapeHTML(shows), name if wordings.key?(name)
    end
  end

  it 'draws only icons that icons.svg has' do
    ids = File.read(File.join(docs, 'icons.svg')).scan(/<symbol id="([^"]+)"/).flatten
    pages.each do |name, html|
      assert_empty html.scan(/href="icons\.svg#([^"]+)"/).flatten.uniq - ids, "#{name} draws a missing icon"
    end
  end

  it 'links only to anchors that exist' do
    pages.each do |name, html|
      html.scan(%r{href="([a-z]+\.html|\./)?#([^"]+)"}).each do |page, anchor|
        target = { nil => name, './' => 'index.html' }.fetch(page, page)
        assert_includes pages.fetch(target).scan(/ id="([^"]+)"/).flatten, anchor, "#{name} links to #{page}##{anchor}"
      end
    end
  end

  # @param html [String]
  # @return [Array<Hash{String => Object}>] each config fragment it shows, one or more of the
  #   config's entries, a last comma allowed
  def fragments(html)
    html.scan(%r{<pre class="file json">(.*?)</pre>}m).flatten.map do |text|
      JSON.parse("{#{CGI.unescapeHTML(text).strip.delete_suffix(',')}}")
    end
  end

  it 'shows config fragments that load, each put in the config in place of its own entries' do
    shown = pages.values.flat_map { fragments(_1) }
    refute_empty shown
    config = JSON.parse(File.read(Puri::Core::Config::EXAMPLE))
    Dir.mktmpdir do |home|
      FileUtils.mkdir_p(File.join(home, 'Documents'))
      shown.each { Puri::Core::Config.from_h(config.merge(_1), env: { 'XDG_CONFIG_HOME' => home, 'HOME' => home }) }
    end
  end

  it "has models.html's model be the one its command runs" do
    page = pages.fetch('models.html')
    model = fragments(page).filter_map { _1['models'] }.first.first['model']
    assert_includes page, "put <code>#{model}</code> after <code>-hf</code>"
  end

  manifest = YAML.load_file(File.join(docs, '..', 'flatpak', 'io.github.mvysny.Puri.yml'))

  it 'says all that the Flatpak may reach, each name explained' do
    names = manifest['finish-args'].grep(/\A--(socket|device|share|filesystem|talk-name)=/)
                                   .map { _1.split('=', 2).last }
    reach = pages.fetch('install.html')[%r{<section id="reach">.*?</section>}m]
    printed = reach[%r{<pre class="file">.*?\n(.*?)</pre>}m, 1].gsub(/\[\d\]|(file|dbus) access/, '').split(/[\s,]+/)
    assert_equal names.sort, printed.reject(&:empty?).sort
    explained = reach.scan(%r{<tr><td>(.*?)</td>}).join.scan(%r{<code>(.*?)</code>}).flatten
    assert_equal names.map { _1.sub(/:\w+\z/, '') }.sort, explained.sort
  end

  it 'runs and removes the app that the Flatpak is, and names its config file' do
    id = manifest['id']
    guide = commands(pages.fetch('install.html'))
    assert_includes guide, "flatpak run #{id}"
    assert_includes guide, "flatpak uninstall --user #{id}"
    pages.each do |name, html|
      paths = html.scan(%r{~/[^<\s]*puri/config\.json})
      assert_empty paths.uniq - ["~/.var/app/#{id}/config/puri/config.json"], name
      refute html.include?('bin/setup'), "#{name} still names bin/setup"
    end
  end

  it "has server.html's service run the config's model, where the config looks for it" do
    page = pages.fetch('server.html')
    config = JSON.parse(File.read(Puri::Core::Config::EXAMPLE))
    port = config['servers'].first['url'][%r{\Ahttp://127\.0\.0\.1:(\d+)\z}, 1]
    assert_includes page, "http://127.0.0.1:#{port}"
    service = commands(page).grep(/&lt;&lt;'EOF'/).fetch(0)
    assert_equal config['models'].first['model'], service[/=-hf (\S+)/, 1]
    assert_includes service, "PublishPort=127.0.0.1:#{port}:"
  end

  it "has dictation.html's service listen where Puri posts a clip by default" do
    page = pages.fetch('dictation.html')
    service = commands(page).grep(/&lt;&lt;'EOF'/).fetch(0)
    url = Puri::Core::Config::DictationTable::URL
    assert_includes service, "PublishPort=127.0.0.1:#{url[/\d+\z/]}:8080"
    assert_includes service, "--inference-path #{Puri::Setup::TranscriptionServer::PATH}"
    assert_equal url, fragments(page).fetch(0).dig('dictation', 'url')
    assert_includes service, "/models/ggml-#{page[/download-ggml-model\.sh (\w+)/, 1]}.bin"
  end

  it "shows on the front page only commands the install guide has, so the two can't drift" do
    guide = commands(pages.fetch('install.html'))
    commands(pages.fetch('index.html')).each { assert_includes guide, _1 }
  end
end
