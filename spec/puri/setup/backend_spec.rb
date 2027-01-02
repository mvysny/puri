# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'tmpdir'
require_relative '../../support/fake_model_server'
require_relative '../../support/scratch_gsettings'

# On a scratch home: a fake model server, a PATH with nothing on it, and mail and documents off, unless an
# example turns them on; `spec/setup_spec.rb` runs their checks.
RSpec.describe Puri::Setup::Backend do
  p = Puri::Protocol

  let(:events) { Thread::Queue.new }
  let(:backend) { described_class.new(env:) { |event| events << p.round_trip(event) } }
  let(:model_server) { FakeModelServer.new(FakeModelServer.router('Ornith-1.5', 'Qwen3.5-4B'), key: 'k3y') }

  around do |example|
    Dir.mktmpdir('puri-backend') do |home|
      @home = home
      example.run
    ensure
      backend.close
      model_server.close
    end
  end

  # @return [Hash{String => String}]
  def env
    { 'HOME' => @home, 'XDG_CONFIG_HOME' => "#{@home}/config", 'XDG_CACHE_HOME' => "#{@home}/cache",
      'PATH' => "#{@home}/bin" }
  end

  # @param entries [Hash{Symbol => Object}] in place of the config's own
  # @return [void]
  def write(**entries)
    path = Puri::Core::Config.user_path(env:)
    FileUtils.mkdir_p(File.dirname(path))
    raw = { thunderbird: { enabled: false }, servers: [{ id: 's1', url: model_server.url, api_key: 'k3y' }],
            models: [{ server: 's1', model: 'Ornith-1.5' }] }
    File.write(path, JSON.generate(raw.merge(entries)))
  end

  # @param type [Class]
  # @yieldparam event [Data] of that class
  # @yieldreturn [Boolean]
  # @return [Data] the first event the block likes
  def wait_for(type)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 5
    loop do
      event = events.pop(timeout: 0.1)
      return event if event.is_a?(type) && yield(event)
      raise "timed out waiting for a #{type}" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
    end
  end

  # @return [Array<Puri::Protocol::Check>] what a whole run found
  def checked
    backend.check
    wait_for(Puri::Protocol::ChecksChanged) { !_1.running }.checks
  end

  it 'implements every SetupBackend method' do
    p::SetupBackend.instance_methods.each do |name|
      refute_equal p::SetupBackend, described_class.instance_method(name).owner, "#{name} is not implemented"
    end
  end

  it 'checks what the config names, each check beside the setting it is about' do
    write(dictation: { url: "#{model_server.url}/v1" },
          models: [{ server: 's1', model: 'Ornith-1.5' }, { server: 's1', model: 'Gone-1' }])
    checks = checked
    assert_equal([%w[server:s1 done], %w[server:s1 todo], %w[dictation done]],
                 checks.map { [_1.about, _1.state] })
    assert_equal "The model, Ornith-1.5, on #{model_server.url}", checks.first.text
    assert_equal "Dictation, on #{model_server.url}/v1", checks.last.text
    assert_equal '/v1/audio/transcriptions', model_server.requests.last
  end

  it 'says what is wrong with the dictation server, and where to read on' do
    port = TCPServer.open('127.0.0.1', 0) { _1.addr[1] }
    write(dictation: { url: "http://127.0.0.1:#{port}" })
    check = checked.last
    assert check.todo?
    assert_includes check.text, "Puri can't dictate on http://127.0.0.1:#{port}: connection refused. " \
                                'https://puri-ai.de/dictation.html says how'
  end

  it 'finds, on the next run, what changed in between' do
    write(models: [{ server: 's1', model: 'Gone-1' }])
    assert checked.first.todo?
    write
    refute checked.first.todo?
    write(servers: [])
    assert_equal ['config'], checked.map(&:id)
    assert_includes checked.first.text, 'The model Ornith-1.5 has no server any more.'
  end

  it "does a check's fix, shows it as busy meanwhile, and what it ended as" do
    documents = File.join(@home, 'Files').tap { FileUtils.mkdir_p(_1) }
    write(documents: { folder: documents })
    ScratchGSettings.around(@home) do
      found = checked.last
      assert_equal ['todo', "Add it to the index's Search Locations"], [found.state, found.action]
      backend.fix('documents')
      busy = wait_for(p::ChecksChanged) { |event| event.checks.any?(&:busy?) }.checks.last
      assert_nil busy.action, 'no second click'
      last = wait_for(p::ChecksChanged) { |event| event.checks.none?(&:busy?) }.checks.last
      assert_equal ['note', nil], [last.state, last.action]
      assert Puri::Setup::SearchLocations.new(env:).covers?(documents)
    end
  end

  it 'does nothing for a check with no action, or none' do
    write
    checked
    backend.fix('server:s1 Ornith-1.5')
    backend.fix('nope')
    assert events.empty? || events.pop.checks.none?(&:busy?)
  end

  it 'hands on the newer release, and knows of none where nothing looks for one' do
    assert_nil backend.newer_release
    github = FakeModelServer.new('', status: '302 Found', location: 'https://github.com/mvysny/puri/releases/tag/99.0')
    releases = Puri::Setup::Releases.new(latest: "#{github.url}/latest")
    other = described_class.new(env:, releases:) { |event| events << p.round_trip(event) }
    releases.start
    release = wait_for(p::ReleaseChanged) { true }.release
    assert_equal ['99.0', release], [release.version, other.newer_release]
  ensure
    releases&.close
    github&.close
  end

  it 'tests a server, saved or not, and says which one it was' do
    good = p::ServerSettings.new(url: model_server.url, api_key: 'k3y')
    backend.test_server(good)
    assert_equal p::ServerTested.new(server: good, models: %w[Ornith-1.5 Qwen3.5-4B], mistake: nil),
                 wait_for(p::ServerTested) { true }
    bad = good.with(api_key: nil)
    backend.test_server(bad)
    assert_equal p::ServerTested.new(server: bad, models: [], mistake: 'it wants a key, and Puri has none for it'),
                 wait_for(p::ServerTested) { true }
  end

  it 'answers a test that fails in a way it never expected' do
    odd = p::ServerSettings.new(url: model_server.url, api_key: "k3y\nk3y")
    _, err = capture_io do
      backend.test_server(odd)
      tested = wait_for(p::ServerTested) { true }
      assert_equal [odd, []], [tested.server, tested.models]
      assert_match(/\AArgumentError: /, tested.mistake)
    end
    assert_includes err, 'ArgumentError'
  end

  it 'reads and saves the settings, or says every mistake and saves none' do
    write
    settings = backend.load_settings
    assert_empty backend.save_settings(settings.with(places: true))
    assert backend.load_settings.places
    mistakes = backend.save_settings(settings.with(models: [], documents: true, documents_folder: '/nope'))
    assert_equal ['Puri needs a model to answer with: add one under Models.',
                  "There's no folder /nope for the documents."], mistakes
    assert_equal ["There's no folder ~nobody-here for the documents."],
                 backend.save_settings(settings.with(documents: true, documents_folder: '~nobody-here'))
    refute backend.load_settings.documents
  end

  it 'has no settings when the file is broken or missing, and says why it saved none' do
    assert_nil backend.load_settings
    write
    settings = backend.load_settings
    File.write(Puri::Core::Config.user_path(env:), '{')
    assert_nil backend.load_settings
    FileUtils.rm_rf("#{@home}/config")
    File.write("#{@home}/config", 'a file where the folder goes')
    assert_match(/\ACan't write .*config\.json: /, backend.save_settings(settings).first)
  end
end
