# frozen_string_literal: true

require 'spec_helper'
require 'json'
require 'tmpdir'
require 'fileutils'

# Each example loads through `env:` pointed at a scratch XDG root and home, so the host's ~/.config
# never takes part.
RSpec.describe Puri::Core::Config do
  # The smallest config that loads; most examples add to it rather than write a whole one.
  let(:minimal) do
    { 'servers' => [{ 'id' => 's1', 'url' => 'http://localhost:8080' }],
      'models' => [{ 'server' => 's1', 'model' => 'qwen' }] }
  end
  let(:maps) { { 'tiles' => 'https://tile.openstreetmap.org/{z}/{x}/{y}.png' } }

  around do |example|
    Dir.mktmpdir do |home|
      Dir.mktmpdir do |user|
        @home = home
        @user = user
        example.run
      end
    end
  end

  # @param body [Hash{String => Object}, String] the config, or the file's text verbatim
  # @param mode [Integer]
  # @return [String] the file's path
  def write(body, mode: 0o600)
    path = File.join(@home, 'puri', 'config.json')
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, body.is_a?(String) ? body : JSON.generate(body))
    File.chmod(mode, path)
    path
  end

  # @param entries [Hash{String => Object}] added to {#minimal}, or in place of its own
  # @return [String] the file's path
  def write_with(entries) = write(minimal.merge(entries))

  # @param models [Array<Hash{String => Object}>] each {#minimal}'s model, with these keys
  # @return [String] the file's path
  def write_models(*models) = write_with('models' => models.map { minimal['models'].first.merge(_1) })

  # @param keys [Hash{String => Object}] added to {#minimal}'s server
  # @return [String] the file's path
  def write_server(keys) = write_with('servers' => [minimal['servers'].first.merge(keys)])

  # @return [Hash{String => String}] `HOME` is a scratch one too, for the Documents folder
  def env = { 'XDG_CONFIG_HOME' => @home, 'HOME' => @user }

  # @return [Puri::Core::Config]
  def load = described_class.load(env:)

  # Writes {Puri::Core::Config::EXAMPLE} as shipped, and the scratch home's Documents folder it
  # reads.
  #
  # @return [String] that folder
  def write_example
    write(File.read(described_class::EXAMPLE))
    File.join(@user, 'Documents').tap { FileUtils.mkdir_p(_1) }
  end

  # @param fragment [String] a regexp source the error message must match
  # @return [void]
  def assert_rejected(fragment)
    error = assert_raises(described_class::Error) { load }
    assert_match(Regexp.new(fragment), error.message)
  end

  describe 'nothing configured' do
    it 'raises with the commands that copy the example where Puri reads it, when there is no file' do
      error = assert_raises(described_class::Error) { load }
      assert_includes error.message, 'no config file found'
      assert_includes error.message, "cp #{described_class::EXAMPLE} #{File.join(@home, 'puri', 'config.json')}"
    end

    it 'points at the example for a file with no models' do
      write({})
      assert_rejected("no model is defined under \"models\"; #{Regexp.escape(described_class::EXAMPLE)}")
    end
  end

  describe 'EXAMPLE, the config the install guide copies' do
    it 'loads: the main model where server.html serves it, the same one with its thinking off writing the titles' do
      write_example
      config = load
      assert_equal %w[Qwen3.5-4B], config.llms.map(&:name)
      assert_equal 'ggml-org/Qwen3.5-4B-GGUF:Q4_K_M', config.primary_llm.model
      assert_equal 'http://127.0.0.1:8080', config.primary_llm.server
      assert config.primary_llm.thinking
      assert_equal config.primary_llm.with(thinking: false), config.titler_llm
    end

    it 'turns every feature on but web search, which waits for a key' do
      docs = write_example
      config = load
      assert_nil config.search
      assert_nil config.thunderbird.profile_dir
      assert_equal docs, config.documents.folder
      assert_equal 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', config.maps.tiles
      assert_equal Puri::Core::Weather::OpenMeteo::URL, config.weather.url
      assert_nil config.dictation.url
      assert_equal 'ggerganov/whisper.cpp:ggml-small.bin', config.dictation.model
    end

    it 'has each feature on a line of its own that can go, comma and all, as tools.html says' do
      write_example
      { documents: %w[documents], weather: %w[weather], maps: %w[maps weather],
        dictation: %w[dictation] }.each do |feature, lines|
        text = File.readlines(described_class::EXAMPLE).grep_v(/\A  "(?:#{lines.join('|')})":/).join
        write(text)
        assert_nil load.public_send(feature)
      end
    end
  end

  describe '.from_h' do
    it 'checks and resolves a config that is in no file' do
      config = described_class.from_h(minimal, env:)
      assert_equal 'http://localhost:8080', config.primary_llm.server
      error = assert_raises(described_class::Error) { described_class.from_h({ 'models' => [] }, env:) }
      assert_includes error.message, 'no model is defined'
    end
  end

  describe 'every mistake at once' do
    it "names each in the file's words, and in the settings window's" do
      error = assert_raises(described_class::Error) do
        described_class.from_h(minimal.merge('servers' => [{ 'id' => 's1', 'url' => 'box:8080' }],
                                             'documents' => { 'folder' => '/nope' }, 'weather' => {},
                                             'dictation' => { 'model' => 'a/b:c.bin', 'language' => 'Slovak' }), env:)
      end
      assert_equal ['server "s1": url: box:8080 is no http(s) URL', 'documents.folder: /nope is not a directory',
                    '"weather" needs "maps": the weather tool finds its place on OpenStreetMap',
                    'dictation.language: "Slovak" is no language code such as en or de, nor auto'],
                   error.message.lines(chomp: true)
      assert_equal ["The model server's address, box:8080, must start with http:// or https://.",
                    "There's no folder /nope for the documents.",
                    'The weather needs places and routes switched on, which find the place.',
                    "Dictation's language, Slovak, is no code such as en or de, nor auto."], error.plain
    end
  end

  describe '.create' do
    it 'copies the example for the user alone to read, once' do
      assert described_class.create(env:)
      path = described_class.user_path(env:)
      assert_equal File.read(described_class::EXAMPLE), File.read(path)
      assert_equal 0o600, File.stat(path).mode & 0o777
      File.write(path, '{}')
      refute described_class.create(env:)
      assert_equal '{}', File.read(path)
    end
  end

  describe '.write' do
    it 'lays the file out as the example is, a line per feature, server and model, readable by the user alone' do
      FileUtils.mkdir_p(File.join(@user, 'Documents'))
      path = write('{}', mode: 0o644)
      described_class.write(minimal.merge('documents' => {}), env:)
      assert_equal <<~JSON, File.read(path)
        {
          "servers": [
            { "id": "s1", "url": "http://localhost:8080" }
          ],
          "models": [
            { "server": "s1", "model": "qwen" }
          ],
          "documents": {}
        }
      JSON
      assert_equal 0o600, File.stat(path).mode & 0o777
    end

    it 'leaves the file alone for a mistake, and nothing beside it' do
      path = write('{ "mine": 1 }')
      assert_raises(described_class::Error) { described_class.write({}, env:) }
      assert_equal '{ "mine": 1 }', File.read(path)
      assert_equal ['config.json'], Dir.children(File.dirname(path))
    end

    it 'writes through a link, as a dotfiles repo has it' do
      path = write('{}')
      target = File.join(@user, 'dotfile.json')
      File.rename(path, target)
      File.symlink(target, path)
      described_class.write(minimal, env:)
      assert File.symlink?(path)
      assert_equal minimal, JSON.parse(File.read(target))
    end
  end

  describe 'search' do
    # @param entry [Hash{String => Object}]
    # @return [void]
    def with_search(entry) = write_with('search' => entry)

    it 'is nil when absent' do
      write(minimal)
      assert_nil load.search
    end

    it 'takes a Brave key, every keyed engine searched' do
      with_search('brave_key' => 'B')
      assert_equal described_class::SearchTable.new(brave_key: 'B'), load.search
    end

    it 'takes an engine list naming engines with keys' do
      with_search('brave_key' => 'B', 'exa_key' => 'E', 'engines' => ['exa'])
      assert_equal %w[exa], load.search.engines
    end

    it 'is nil with neither key, whatever it names' do
      with_search('engines' => ['brave'], 'brave_key' => ' ')
      assert_nil load.search
    end

    it 'rejects duckduckgo: it returns no page text' do
      with_search('brave_key' => 'B', 'engines' => %w[brave duckduckgo])
      assert_rejected('duckduckgo returns no page text')
    end

    it 'rejects an engine named without its key' do
      with_search('brave_key' => 'B', 'engines' => ['exa'])
      assert_rejected('exa')
    end

    it 'rejects an unknown engine' do
      with_search('brave_key' => 'B', 'engines' => ['bing'])
      assert_rejected('unknown engine.*bing')
    end

    it 'rejects an unknown key' do
      with_search('brave_key' => 'B', 'confirm' => false)
      assert_rejected('confirm')
    end
  end

  describe 'thunderbird' do
    it 'discovers the profile when absent' do
      write(minimal)
      assert_equal described_class::ThunderbirdTable.new, load.thunderbird
    end

    it 'takes a profile directory, ~ expanded' do
      write_with('thunderbird' => { 'profile_dir' => '~/tb/x' })
      assert_equal File.expand_path('~/tb/x'), load.thunderbird.profile_dir
    end

    it 'is nil when switched off' do
      write_with('thunderbird' => { 'enabled' => false })
      assert_nil load.thunderbird
    end

    it 'rejects a blank profile directory' do
      write_with('thunderbird' => { 'profile_dir' => ' ' })
      assert_raises(described_class::Error) { load }
    end

    it 'stays off in a config built in code' do
      assert_nil described_class.new(llms: [], servers: []).thunderbird
    end

    it "rejects another user's folder when there's no such user, beside the other mistakes" do
      write_with('thunderbird' => { 'profile_dir' => '~no-such-user' }, 'documents' => { 'folder' => '~nobody-here' })
      error = assert_raises(described_class::Error) { load }
      assert_match(/^thunderbird\.profile_dir: ~no-such-user: /, error.message)
      assert_match(/^documents\.folder: ~nobody-here: /, error.message)
      assert_equal ["There's no folder ~no-such-user for Thunderbird's profile.",
                    "There's no folder ~nobody-here for the documents."], error.plain
    end
  end

  describe 'documents' do
    around do |example|
      Dir.mktmpdir('puri-docs') do |folder|
        @folder = folder
        example.run
      end
    end

    it 'is off without the entry' do
      write(minimal)
      assert_nil load.documents
    end

    it 'resolves the folder, its notes and its memory' do
      write_with('documents' => { 'folder' => @folder })
      documents = load.documents
      assert_equal described_class::Documents.new(folder: @folder), documents
      assert_equal File.join(@folder, 'Notes', 'PURI.md'), documents.memory
    end

    # @param line [String] user-dirs.dirs' Documents line, as xdg-user-dirs writes it
    # @return [void]
    def user_dirs(line) = File.write(File.join(@home, 'user-dirs.dirs'), "# written by xdg-user-dirs-update\n#{line}\n")

    it "defaults to the desktop's own Documents folder, named in its language" do
      FileUtils.mkdir_p(File.join(@user, 'Dokumenty'))
      user_dirs('XDG_DOCUMENTS_DIR="$HOME/Dokumenty"')
      write_with('documents' => {})
      assert_equal File.join(@user, 'Dokumenty'), load.documents.folder
    end

    it 'takes an absolute path from user-dirs.dirs' do
      user_dirs(%(XDG_DOCUMENTS_DIR="#{@folder}"))
      write_with('documents' => {})
      assert_equal @folder, load.documents.folder
    end

    it 'falls back to ~/Documents without user-dirs.dirs' do
      FileUtils.mkdir_p(File.join(@user, 'Documents'))
      write_with('documents' => {})
      assert_equal File.join(@user, 'Documents'), load.documents.folder
    end

    it 'never takes the home itself, which is xdg-user-dirs switching the folder off' do
      user_dirs('XDG_DOCUMENTS_DIR="$HOME/"')
      write_with('documents' => {})
      assert_rejected("documents.folder: #{Regexp.escape(File.join(@user, 'Documents'))} is not a directory")
    end

    it 'rejects a folder that is not a directory' do
      write_with('documents' => { 'folder' => "#{@folder}/nope" })
      assert_rejected('documents.folder')
    end
  end

  describe 'maps' do
    it 'is off without the entry' do
      write(minimal)
      assert_nil load.maps
    end

    it 'takes the tiles' do
      write_with('maps' => maps)
      assert_equal 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', load.maps.tiles
    end

    it 'rejects a tile URL missing a placeholder, or not over HTTP' do
      write_with('maps' => { 'tiles' => 'https://tile.example/{z}/{x}.png' })
      assert_rejected('maps.tiles: .* has no \{y\}')
      write_with('maps' => { 'tiles' => 'file:///tiles/{z}/{x}/{y}.png' })
      assert_rejected('maps.tiles: .* is no http\(s\) URL')
    end

    it 'requires the tiles in the entry' do
      write_with('maps' => {})
      assert_rejected('maps.tiles')
    end
  end

  describe 'weather' do
    it 'is off without the entry' do
      write_with('maps' => maps)
      assert_nil load.weather
    end

    it "is on with an empty entry, asking Open-Meteo's public API" do
      write_with('maps' => maps, 'weather' => {})
      assert_equal 'https://api.open-meteo.com', load.weather.url
    end

    it 'takes a self-hosted Open-Meteo, over HTTP only' do
      write_with('maps' => maps, 'weather' => { 'url' => 'http://127.0.0.1:8080' })
      assert_equal 'http://127.0.0.1:8080', load.weather.url
      write_with('maps' => maps, 'weather' => { 'url' => '127.0.0.1:8080' })
      assert_rejected('weather.url: .* is no http\(s\) URL')
    end

    it 'needs maps, which finds its places' do
      write_with('weather' => {})
      assert_rejected('"weather" needs "maps"')
    end
  end

  describe 'dictation' do
    it 'is off without the entry' do
      write(minimal)
      assert_nil load.dictation
    end

    it 'takes the URL, on whisper-1 with no key by default, leaving the language to the server' do
      write_with('dictation' => { 'url' => 'http://127.0.0.1:8081' })
      assert_equal Puri::Core::Config::DictationTable.new(url: 'http://127.0.0.1:8081', api_key: nil,
                                                          model: 'whisper-1', language: 'auto'), load.dictation
    end

    it 'requires an http(s) URL' do
      write_with('dictation' => { 'url' => '127.0.0.1:8081' })
      assert_rejected('dictation.url: .* is no http\(s\) URL')
    end

    it 'runs whisper-cli without a url, on the file of a repo the model names' do
      write_with('dictation' => { 'model' => 'ggerganov/whisper.cpp:ggml-small.bin' })
      dictation = load.dictation
      assert_nil dictation.url
      assert_equal 'ggerganov/whisper.cpp:ggml-small.bin', dictation.model
      assert_equal 'auto', dictation.language
    end

    it 'needs, without a url, the model whisper-cli loads, and no key' do
      write_with('dictation' => {})
      assert_rejected('dictation.model: without a url, Puri runs whisper-cli')
      write_with('dictation' => { 'model' => 'whisper-1' })
      assert_rejected('dictation.model: .*org/repo:file')
      write_with('dictation' => { 'model' => 'a/b:c.bin', 'api_key' => 'k' })
      assert_rejected('dictation.api_key: a key goes with a url')
    end

    it 'takes a language code, and nothing else' do
      write_with('dictation' => { 'model' => 'a/b:c.bin', 'language' => 'sk' })
      assert_equal 'sk', load.dictation.language
      write_with('dictation' => { 'model' => 'a/b:c.bin', 'language' => 'Slovak' })
      assert_rejected('dictation.language: "Slovak" is no language code')
    end
  end

  describe 'servers and models' do
    it 'needs a url for every server, saying where to read how to run one' do
      write_with('servers' => [*minimal['servers'], { 'id' => 'spare' }])
      assert_rejected('server "spare" has no url, .*https://puri-ai\.de/server\.html')
    end

    it "resolves a model's server id into that server's URL and key" do
      write_with('servers' => [{ 'id' => 'grok', 'url' => 'https://api.x.ai/v1', 'api_key' => 'xai-secret',
                                 'max_concurrent_requests' => 4 }],
                 'models' => [{ 'server' => 'grok', 'model' => 'grok-4.5', 'context_window' => 500_000 }])
      llm = load.primary_llm
      assert_equal 'https://api.x.ai/v1', llm.server
      assert_equal 'xai-secret', llm.api_key
      assert_equal 500_000, llm.context_window
      assert_equal 4, load.servers.first.max_concurrent_requests
    end

    it 'leaves the optional keys nil, params empty and frozen, and thinking on' do
      write(minimal)
      llm = load.primary_llm
      assert_nil llm.api_key
      assert_nil llm.context_window
      assert_empty llm.params
      assert_predicate llm.params, :frozen?
      assert llm.thinking
    end

    it 'takes the first model as the primary, and titles on it with its thinking off, whatever the others are' do
      write_models({}, { 'model' => 'other' })
      config = load
      assert_equal %w[qwen other], config.llms.map(&:name)
      assert_equal config.primary_llm.with(thinking: false), config.titler_llm
    end

    it "builds a pikuri transport from a model, carrying its params and always saying whether it's to think" do
      write_example
      config = load
      transport = config.titler_llm.transport
      assert_equal 'http://127.0.0.1:8080/v1', transport.api_base
      assert_equal 'ggml-org/Qwen3.5-4B-GGUF:Q4_K_M', transport.model
      assert_equal 'not-needed', transport.api_key
      assert_equal({ temperature: 1.0, top_p: 0.95, top_k: 20, min_p: 0.0, presence_penalty: 1.5,
                     chat_template_kwargs: { enable_thinking: false } }, transport.params)
      assert_equal({ enable_thinking: true }, config.primary_llm.transport.params[:chat_template_kwargs])
    end

    it "keeps the chat template's other arguments beside it" do
      write_models('params' => { 'chat_template_kwargs' => { 'reasoning_effort' => 'low' } })
      assert_equal({ chat_template_kwargs: { reasoning_effort: 'low', enable_thinking: true } },
                   load.primary_llm.transport.params)
    end

    it 'keeps a server no model names' do
      write_with('servers' => [*minimal['servers'], { 'id' => 'spare', 'url' => 'http://spare:8080' }])
      assert_equal %w[s1 spare], load.servers.map(&:id)
    end

    it 'names each model as shortly as tells it from the others' do
      qwen = 'ggml-org/Qwen3.5-4B-GGUF'
      write_with('servers' => [*minimal['servers'], { 'id' => 's2', 'url' => 'http://box:8080' }],
                 'models' => [{ 'server' => 's1', 'model' => 'ornith-ai/Ornith-1.5-35B-A3B-GGUF:Q4_K_M' },
                              { 'server' => 's1', 'model' => 'ornith-ai/Ornith-1.5-35B-A3B-GGUF:Q4_K_M',
                                'thinking' => false },
                              { 'server' => 's1', 'model' => "#{qwen}:Q8_0" },
                              { 'server' => 's1', 'model' => "#{qwen}:Q4_K_M" },
                              { 'server' => 's2', 'model' => "#{qwen}:Q4_K_M" },
                              { 'server' => 's2', 'model' => 'qwen3:4b' }])
      assert_equal ['Ornith-1.5-35B-A3B', 'Ornith-1.5-35B-A3B, no thinking', "#{qwen}:Q8_0",
                    "#{qwen}:Q4_K_M on http://localhost:8080", "#{qwen}:Q4_K_M on http://box:8080", 'qwen3:4b'],
                   load.llms.map(&:name)
    end
  end

  describe 'rejected' do
    it "rejects an unknown top-level key, such as pikuri-web's web" do
      write_with('web' => { 'user' => 'u' })
      assert_rejected('web')
    end

    it 'rejects an api_key on a model: it belongs on the server' do
      write_models('api_key' => 'k')
      assert_rejected('api_key')
    end

    it 'rejects a blank model' do
      write_models('model' => ' ')
      assert_rejected('model')
    end

    it 'rejects a non-positive context_window' do
      write_models('context_window' => 0)
      assert_rejected('context_window')
    end

    it 'rejects params, or the chat template arguments in it, that is no object' do
      write_models('params' => 'x')
      assert_rejected('params')
      write_models('params' => { 'chat_template_kwargs' => 'x' })
      assert_rejected('model "qwen": params.chat_template_kwargs must be an object')
    end

    it 'rejects a non-positive max_concurrent_requests' do
      write_server('max_concurrent_requests' => 0)
      assert_rejected('max_concurrent_requests')
    end

    it 'rejects two servers of one id' do
      write_with('servers' => minimal['servers'] * 2)
      assert_rejected('servers')
    end

    it 'rejects a model listed twice, which the menu could not tell apart' do
      write_models({}, { 'context_window' => 4096 })
      assert_rejected('models: "qwen" is listed twice')
    end

    it 'rejects a model on an unknown server, listing the known ids' do
      write_models('server' => 'nope')
      assert_rejected('model "qwen": no server has id "nope"; known: "s1"')
    end

    it 'words a mistake for JSON' do
      write_with('servers' => minimal['servers'].first)
      assert_rejected('servers: .*wrap it in \[ \]')
    end

    it 'names the file and the line for malformed JSON' do
      path = write(%({\n  "documents": {}\n  "weather": {}\n}\n))
      assert_rejected("#{Regexp.escape(path)} isn't valid JSON: .*line 3")
    end

    it 'names the file for text that is not UTF-8' do
      path = write(JSON.generate(minimal.merge('documents' => { 'folder' => '/Müller' })).encode('ISO-8859-1'))
      assert_rejected("#{Regexp.escape(path)} isn't UTF-8 text")
    end

    it 'names the file for JSON that is no object' do
      path = write('[]')
      assert_rejected("#{Regexp.escape(path)} must hold one JSON object")
    end
  end

  describe 'a link to a file that is gone' do
    let(:target) { File.join(@user, 'dotfiles.json') }
    let(:path) { File.join(@home, 'puri', 'config.json') }

    before do
      FileUtils.mkdir_p(File.dirname(path))
      File.symlink(target, path)
    end

    it 'is never written over, and the error names both' do
      refute described_class.create(env:)
      assert_rejected("#{Regexp.escape(path)} links to #{Regexp.escape(target)}, which isn't there")
      assert_raises(SystemCallError) { described_class.write(minimal, env:) }
      assert_equal target, File.readlink(path)
      refute File.exist?(target)
    end

    it 'is written through once the file is back' do
      File.write(target, '{}')
      described_class.write(minimal, env:)
      assert_equal minimal, JSON.parse(File.read(target))
      assert File.symlink?(path)
    end
  end

  describe 'a file holding an api_key' do
    let(:body) { minimal.merge('servers' => [minimal['servers'].first.merge('api_key' => 'k')]) }

    it 'warns when others can read it' do
      write(body, mode: 0o644)
      assert_output(nil, /chmod 600/) { load }
    end

    it 'stays quiet at 0600' do
      write(body)
      assert_output(nil, '') { load }
    end

    it "warns for a search engine's key too" do
      write(minimal.merge('search' => { 'exa_key' => 'E' }), mode: 0o644)
      assert_output(nil, /chmod 600/) { load }
    end

    it "warns for the dictation server's key too" do
      write(minimal.merge('dictation' => { 'url' => 'https://api.example', 'api_key' => 'k' }), mode: 0o644)
      assert_output(nil, /chmod 600/) { load }
    end
  end
end
