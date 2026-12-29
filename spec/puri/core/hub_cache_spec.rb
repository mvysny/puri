# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'

# A hand-built cache in `huggingface_hub`'s layout, as `hf` writes it.
RSpec.describe Puri::Core::HubCache do
  around do |example|
    Dir.mktmpdir('puri-hub') do |root|
      @root = root
      example.run
    end
  end

  let(:cache) { described_class.new(env: { 'LLAMA_CACHE' => @root }) }

  # @param repo [String] `org/repo`
  # @param files [Array<String>] each a link to a blob of its own, perhaps in a folder
  # @param commit [String]
  # @return [String] the snapshot's folder
  def download(repo, *files, commit: 'abc123')
    base = File.join(@root, "models--#{repo.sub('/', '--')}")
    snapshot = File.join(base, 'snapshots', commit)
    FileUtils.mkdir_p([snapshot, File.join(base, 'blobs'), File.join(base, 'refs')])
    files.each_with_index do |name, i|
      File.write(File.join(base, 'blobs', "blob#{i}"), name)
      FileUtils.mkdir_p(File.dirname(File.join(snapshot, name)))
      File.symlink("#{'../' * (2 + name.count('/'))}blobs/blob#{i}", File.join(snapshot, name))
    end
    File.write(File.join(base, 'refs', 'main'), commit)
    snapshot
  end

  describe '#file' do
    it 'finds a file of the repo by its name' do
      dir = download('ggerganov/whisper.cpp', 'ggml-small.bin')
      assert_equal File.join(dir, 'ggml-small.bin'), cache.file('ggerganov/whisper.cpp:ggml-small.bin')
      assert_nil cache.file('ggerganov/whisper.cpp:ggml-base.bin')
      File.delete(File.realpath(File.join(dir, 'ggml-small.bin')))
      assert_nil cache.file('ggerganov/whisper.cpp:ggml-small.bin'), 'a link to a missing blob is no file'
    end

    it 'follows refs/main, not any snapshot' do
      download('ggerganov/whisper.cpp', 'ggml-small.bin', commit: 'old')
      download('ggerganov/whisper.cpp', 'ggml-base.bin', commit: 'new')
      assert_nil cache.file('ggerganov/whisper.cpp:ggml-small.bin')
    end
  end

  describe '.root' do
    it 'reads the variables in the order llama.cpp does' do
      assert_equal '/l', described_class.root({ 'LLAMA_CACHE' => '/l', 'HF_HUB_CACHE' => '/h' })
      assert_equal '/h', described_class.root({ 'HF_HUB_CACHE' => '/h', 'HF_HOME' => '/hf' })
      assert_equal '/hf/hub', described_class.root({ 'HF_HOME' => '/hf', 'XDG_CACHE_HOME' => '/x' })
      assert_equal '/x/huggingface/hub', described_class.root({ 'XDG_CACHE_HOME' => '/x', 'HOME' => '/home/u' })
      assert_equal '/home/u/.cache/huggingface/hub', described_class.root({ 'HOME' => '/home/u' })
    end
  end
end
