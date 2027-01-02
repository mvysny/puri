# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'

RSpec.describe Puri::Core::SettingsFile do
  config = Puri::Core::Config

  around do |example|
    Dir.mktmpdir('puri-settings') do |home|
      @home = home
      FileUtils.mkdir_p(File.join(home, 'Documents'))
      example.run
    end
  end

  # @return [Hash{String => String}]
  def env = { 'HOME' => @home, 'XDG_CONFIG_HOME' => "#{@home}/config" }

  # @param raw [Hash{String => Object}]
  # @return [Puri::Protocol::Settings] read from a file that holds it
  def load(raw)
    path = Puri::Core::Config.user_path(env:)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, JSON.generate(raw))
    described_class.load(env:)
  end

  # @param settings [Puri::Protocol::Settings]
  # @return [Hash{String => Object}] the file, once saved
  def saved(settings)
    described_class.save(settings, env:)
    JSON.parse(File.read(Puri::Core::Config.user_path(env:)))
  end

  let(:example) { JSON.parse(File.read(config::EXAMPLE)) }

  it 'saves the example as it was, its sampling numbers included' do
    settings = load(example)
    assert settings.mail && settings.documents && settings.places && settings.weather
    refute settings.dictation
    assert_equal example, saved(settings)
    assert_equal File.read(config::EXAMPLE).lines.first(6), File.readlines(config.user_path(env:)).first(6)
  end

  it 'keeps every key the config can hold' do
    full = {
      'thunderbird' => { 'enabled' => false, 'profile_dir' => '~/tb' }, 'documents' => { 'folder' => @home },
      'maps' => { 'tiles' => 'http://t/{z}/{x}/{y}' }, 'weather' => { 'url' => 'http://w' },
      'dictation' => { 'url' => 'http://d', 'api_key' => 'dk', 'model' => 'whisper-9', 'language' => 'de' },
      'search' => { 'brave_key' => 'B', 'exa_key' => 'E', 'engines' => ['exa'] },
      'release_check' => false,
      'servers' => [{ 'id' => 'mine', 'url' => 'http://m', 'api_key' => 'k', 'max_concurrent_requests' => 2 }],
      'models' => [{ 'server' => 'mine', 'model' => 'm', 'thinking' => false, 'context_window' => 9,
                     'params' => { 'chat_template_kwargs' => { 'a' => 1 } } }]
    }
    assert_equal full, saved(load(full))
  end

  it 'takes the entry of a feature switched off out, and gives it its defaults when switched on again' do
    off = load(example).with(mail: false, documents: false, places: false)
    raw = saved(off)
    assert_equal %w[thunderbird servers models], raw.keys, 'the weather goes with the places'
    assert_equal({ 'enabled' => false }, raw['thunderbird'])
    on = described_class.load(env:).with(mail: true, documents: true, places: true, weather: true)
    assert_equal example, saved(on)
  end

  it 'looks for a newer Puri unless the file says no' do
    settings = load(example)
    assert settings.release_check
    assert_equal false, saved(settings.with(release_check: false))['release_check']
    refute described_class.load(env:).release_check
  end

  it 'shows a default as an empty field, and takes an empty or blank one for it' do
    settings = load(example.merge('dictation' => { 'model' => 'whisper-1', 'language' => 'auto' }))
    assert_nil settings.tiles
    assert_nil settings.weather_url
    assert_nil settings.dictation_model
    assert_nil settings.dictation_language
    assert_equal example.merge('dictation' => { 'url' => 'http://127.0.0.1:8081' }),
                 saved(settings.with(tiles: ' ', weather_url: '', documents_folder: ' ', brave_key: '',
                                     dictation_url: ' '))
  end

  it "starts dictation on this computer's own server, which it names, when switched on" do
    settings = load(example)
    assert_equal 'http://127.0.0.1:8081', settings.dictation_url
    assert_equal({ 'url' => 'http://127.0.0.1:8081' }, saved(settings.with(dictation: true))['dictation'])
  end

  it 'drops an engine whose key was cleared, which no row of the window names' do
    settings = load(example.merge('search' => { 'brave_key' => 'B', 'exa_key' => 'E', 'engines' => ['brave'] }))
    assert_equal({ 'exa_key' => 'E' }, saved(settings.with(brave_key: nil))['search'])
    refute saved(settings.with(brave_key: nil, exa_key: nil)).key?('search')
  end

  it 'uses an engine whose key was added, but not one the file had a key for and left out' do
    search = { 'brave_key' => 'B', 'engines' => ['brave'] }
    settings = load(example.merge('search' => search))
    assert_equal search, saved(settings)['search']
    assert_equal({ 'brave_key' => 'B', 'exa_key' => 'E', 'engines' => %w[brave exa] },
                 saved(settings.with(exa_key: 'E'))['search'])
    settings = load(example.merge('search' => { **search, 'exa_key' => 'E' }))
    assert_equal ['brave'], saved(settings.with(exa_key: 'E2'))['search']['engines']
  end

  it 'reads settings that contradict each other, for the window to mend' do
    settings = load(example.merge('documents' => { 'folder' => '/nope' }, 'servers' => []))
    assert_equal '/nope', settings.documents_folder
    error = assert_raises(config::Error) { described_class.save(settings, env:) }
    assert_equal 2, error.plain.size, error.plain.inspect
    assert_raises(config::Error) { load('nope' => 1) }
  end
end
