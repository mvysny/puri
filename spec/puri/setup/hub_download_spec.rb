# frozen_string_literal: true

require 'tmpdir'
require_relative '../../support/fake_hugging_face'

RSpec.describe Puri::Setup::HubDownload do
  whisper = "lmgg#{'w' * 3000}"
  let(:repos) do
    {
      'ggerganov/whisper.cpp' => { 'ggml-small.bin' => whisper, 'ggml-base.bin' => 'base' }
    }
  end

  around do |example|
    Dir.mktmpdir('puri-hub') do |root|
      @root = root
      example.run
    ensure
      @hf&.close
    end
  end

  let(:cache) { Puri::Core::HubCache.new(env: { 'LLAMA_CACHE' => @root }) }

  # @param options [Hash{Symbol => Object}] {FakeHuggingFace}'s
  # @return [Puri::Setup::HubDownload]
  def download(**options)
    @hf = FakeHuggingFace.new(repos, **options)
    described_class.new(cache, env: { 'HF_ENDPOINT' => @hf.url })
  end

  # @param repo [String]
  # @return [String] the `.incomplete` file of `content`'s blob
  def partial(repo, content)
    File.join(cache.repo_dir(repo), 'blobs', "#{Digest::SHA256.hexdigest(content)}.incomplete")
  end

  it 'downloads the file into the cache, where HubCache finds it, reporting its progress' do
    hub = download
    plan = hub.file('ggerganov/whisper.cpp:ggml-small.bin')
    assert_equal ['ggml-small.bin'], plan.files.map(&:name)
    assert_equal [whisper.bytesize, 0], [plan.size, plan.fetched]

    seen = []
    hub.fetch(plan) { seen << _1 }
    path = cache.file('ggerganov/whisper.cpp:ggml-small.bin')
    assert_equal whisper, File.read(path)
    assert File.symlink?(path), 'the snapshot links to the blob, as huggingface_hub lays it out'
    assert_equal FakeHuggingFace::COMMIT, File.read(File.join(cache.repo_dir('ggerganov/whisper.cpp'), 'refs', 'main'))
    assert_equal whisper.bytesize, seen.last
    assert_equal seen.sort, seen
  end

  it 'carries on from where a download stopped, with a Range' do
    FileUtils.mkdir_p(File.dirname(partial('ggerganov/whisper.cpp', whisper)))
    File.write(partial('ggerganov/whisper.cpp', whisper), whisper[0, 1000])
    hub = download
    plan = hub.file('ggerganov/whisper.cpp:ggml-small.bin')
    assert_equal 1000, plan.fetched

    hub.fetch(plan)
    assert_equal whisper, File.read(cache.file('ggerganov/whisper.cpp:ggml-small.bin'))
    assert_includes @hf.requests, '/cdn/ggerganov/whisper.cpp/ggml-small.bin bytes=1000-'
    refute File.exist?(partial('ggerganov/whisper.cpp', whisper))
  end

  it 'starts over when the server sends the whole file for a Range' do
    FileUtils.mkdir_p(File.dirname(partial('ggerganov/whisper.cpp', whisper)))
    File.write(partial('ggerganov/whisper.cpp', whisper), whisper[0, 1000])
    hub = download(ranges: false)
    hub.fetch(hub.file('ggerganov/whisper.cpp:ggml-small.bin'))
    assert_equal whisper, File.read(cache.file('ggerganov/whisper.cpp:ggml-small.bin'))
  end

  it 'throws away a file that came down damaged, saying so' do
    hub = download(damaged: ['ggml-small.bin'])
    plan = hub.file('ggerganov/whisper.cpp:ggml-small.bin')
    error = assert_raises(described_class::Error) { hub.fetch(plan) }
    assert_includes error.message, "doesn't match Hugging Face's SHA-256"
    refute File.exist?(partial('ggerganov/whisper.cpp', whisper)), 'the next run starts over'
    assert_nil cache.file('ggerganov/whisper.cpp:ggml-small.bin')
  end

  it 'only links a blob it has, as after the repo moved on to another commit' do
    hub = download
    hub.fetch(hub.file('ggerganov/whisper.cpp:ggml-small.bin'))
    File.write(File.join(cache.repo_dir('ggerganov/whisper.cpp'), 'refs', 'main'), 'older')
    assert_nil cache.file('ggerganov/whisper.cpp:ggml-small.bin')

    plan = hub.file('ggerganov/whisper.cpp:ggml-small.bin')
    assert_equal plan.size, plan.fetched
    hub.fetch(plan)
    assert_equal whisper, File.read(cache.file('ggerganov/whisper.cpp:ggml-small.bin'))
    assert_equal(1, @hf.requests.count { _1.start_with?('/cdn/') })
  end

  it 'says what Hugging Face lacks' do
    hub = download
    assert_includes assert_raises(described_class::Error) { hub.file('ggerganov/none:ggml-small.bin') }.message,
                    'Hugging Face has no model ggerganov/none'
    assert_includes assert_raises(described_class::Error) { hub.file('ggerganov/whisper.cpp:ggml-tiny.bin') }.message,
                    'has no file ggml-tiny.bin'
  end

  it "says it can't reach a server that isn't there" do
    port = TCPServer.open('127.0.0.1', 0) { _1.addr[1] }
    hub = described_class.new(cache, env: { 'HF_ENDPOINT' => "http://127.0.0.1:#{port}" })
    assert_includes assert_raises(described_class::Error) { hub.file('ggerganov/whisper.cpp:ggml-small.bin') }.message,
                    "can't reach 127.0.0.1"
  end
end
