# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'

RSpec.describe Puri::Core::LlamaServer::Runtime do
  image = described_class::IMAGE

  around do |example|
    Dir.mktmpdir('puri-runtime') do |dir|
      @dir = dir
      @bin = FileUtils.mkdir_p(File.join(dir, 'bin')).first
      @podman = FakePodman.install(@bin)
      example.run
    end
  end

  # @param nvidia [Boolean] whether NVIDIA's driver is loaded
  # @param dri [Boolean] whether the box has `/dev/dri`
  # @param path [Array<String>] `PATH`'s folders
  # @return [Puri::Core::LlamaServer::Runtime]
  def runtime(nvidia: false, dri: true, path: [@bin])
    FileUtils.touch(File.join(@dir, 'nvidia')) if nvidia
    FileUtils.mkdir_p(File.join(@dir, 'dri')) if dri
    described_class.new(name: 'puri-test', env: { 'PATH' => path.join(':') }, podman: [@podman],
                        nvidia: File.join(@dir, 'nvidia'), dri: File.join(@dir, 'dri'))
  end

  # @param dir [String]
  # @return [String] the stand-in llama-server put there
  def llama_server(dir) = FakeLlamaServer.install(FileUtils.mkdir_p(dir).first)

  it 'runs the image in podman, the hub cache read-only at its own path, the key from the environment' do
    FakePodman.pull(@bin, image)
    llama_server(@bin)
    assert_equal [@podman, 'run', '--rm', '--replace', '--name', 'puri-test', '--pull', 'never', '--network', 'host',
                  '--device', File.join(@dir, 'dri'), '-e', 'LLAMA_API_KEY', '-e', 'LLAMA_CACHE=/home/u/hub',
                  '-v', '/home/u/hub:/home/u/hub:ro,z', image],
                 runtime.command('/home/u/hub')
  end

  it 'hands the container no graphics where the box has none' do
    FakePodman.pull(@bin, image)
    refute_includes runtime(dri: false).command('/home/u/hub'), '--device'
  end

  it "runs the first llama-server on PATH where podman hasn't the image" do
    FakePodman.pull(@bin, 'ghcr.io/ggml-org/llama.cpp@sha256:0ld')
    first = llama_server(File.join(@dir, 'first'))
    llama_server(File.join(@dir, 'second'))
    assert_equal [first], runtime(path: [@bin, File.join(@dir, 'first'), File.join(@dir, 'second')]).command('/hub')
  end

  it 'runs a llama-server on PATH where there is no podman' do
    path = llama_server(File.join(@dir, 'apt'))
    plain = described_class.new(env: { 'PATH' => File.join(@dir, 'apt') }, podman: [File.join(@dir, 'no-podman')],
                                nvidia: File.join(@dir, 'nvidia'))
    refute plain.image?
    assert_equal [path], plain.command('/hub')
  end

  it "runs the host's llama-server on NVIDIA's driver, though podman has the image" do
    FakePodman.pull(@bin, image)
    path = llama_server(@bin)
    nvidia = runtime(nvidia: true)
    assert nvidia.image?
    assert_equal [path], nvidia.command('/hub')
  end

  it "says how to install llama-server on NVIDIA's driver without one" do
    FakePodman.pull(@bin, image)
    error = assert_raises(described_class::Error) { runtime(nvidia: true).command('/hub') }
    assert_equal "On NVIDIA's graphics, Puri runs its model on llama-server, which isn't installed. " \
                 "#{Puri::SETUP}, run in a terminal, says how to install it.", error.message
  end

  it 'says bin/setup sets one up where there is neither the image nor a llama-server' do
    error = assert_raises(described_class::Error) { runtime.command('/hub') }
    assert_equal "Puri has nothing to run its model on: podman has no llama.cpp image, and there's no llama-server. " \
                 "#{Puri::SETUP}, run in a terminal, sets one up.", error.message
  end
end
