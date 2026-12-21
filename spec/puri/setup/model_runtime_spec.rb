# frozen_string_literal: true

require 'fileutils'
require 'stringio'
require 'tmpdir'

RSpec.describe Puri::Setup::ModelRuntime do
  image = Puri::Core::LlamaServer::Runtime::IMAGE

  around do |example|
    Dir.mktmpdir('puri-model-runtime') do |dir|
      @dir = dir
      @bin = FileUtils.mkdir_p(File.join(dir, 'bin')).first
      @apt = FileUtils.mkdir_p(File.join(dir, 'apt')).first
      example.run
    end
  end

  # @param nvidia [Boolean] whether NVIDIA's driver is loaded
  # @param podman [Boolean] whether podman is installed
  # @return [Puri::Setup::ModelRuntime] on `PATH` of {@bin} and {@apt}
  def checks(nvidia: false, podman: true)
    FileUtils.touch(File.join(@dir, 'nvidia')) if nvidia
    env = { 'PATH' => [@bin, @apt].join(':') }
    runtime = Puri::Core::LlamaServer::Runtime.new(env:, podman: [podman ? FakePodman.install(@bin) : 'podman'],
                                                   nvidia: File.join(@dir, 'nvidia'))
    described_class.new(runtime:, env:)
  end

  # @param name [String] a command to put in {@apt}
  # @return [String] its path
  def apt(name)
    path = File.join(@apt, name)
    File.write(path, "#!/bin/sh\n")
    File.chmod(0o755, path)
    path
  end

  # @param check [Symbol] {Puri::Setup::ModelRuntime}'s
  # @param models [Puri::Setup::ModelRuntime]
  # @param answers [String] what the user types
  # @return [String] what it printed, each message on one line, as the terminal wrapped it
  def run(check, models = checks, answers = '')
    out = StringIO.new
    models.public_send(check, Puri::Setup::Terminal.new(input: StringIO.new(answers), output: out))
    out.string.gsub(/\n {2}(?=\S)/, ' ')
  end

  it 'passes where podman has the image' do
    models = checks
    FakePodman.pull(@bin, image)
    assert_equal "✓ llama.cpp's image in podman, which runs the model\n", run(:llama, models)
  end

  it 'downloads the image once the user says yes, saying how big it is' do
    out = run(:llama, checks, "y\n")
    assert_includes out, "? llama.cpp's image, which runs the model, isn't downloaded. Download it from GitHub, " \
                         '322 MB? [Y/n]'
    assert_includes out, "✓ llama.cpp's image in podman, which runs the model, downloaded\n"
    assert_includes File.read(File.join(@bin, 'images')), image
  end

  it 'downloads nothing on a no, naming the llama-server Puri runs until then' do
    path = apt('llama-server')
    out = run(:llama, checks, "n\n")
    assert_includes out, "✗ llama.cpp's image, which runs the model, isn't downloaded: bin/setup downloads it. " \
                         "Until then, Puri runs it on #{path}."
    refute File.exist?(File.join(@bin, 'images'))
  end

  it 'says a download failed, podman having said why' do
    models = checks
    FileUtils.touch(File.join(@bin, 'pull-fails'))
    assert_includes run(:llama, models, "y\n"), "✗ llama.cpp's image didn't download: podman's message above says why."
  end

  it 'prints the apt line for podman where it is missing' do
    out = run(:llama, checks(podman: false))
    assert_includes out, "✗ The model runs in podman, which isn't installed. Install it, then run bin/setup again:"
    assert_includes out, "\n      sudo apt install podman\n"
  end

  it "runs the computer's llama-server on NVIDIA's graphics, never asking for the image" do
    path = apt('llama-server')
    assert_equal "✓ llama-server, #{path}, which runs the model on NVIDIA's graphics\n",
                 run(:llama, checks(nvidia: true))
  end

  it "prints the apt line for llama.cpp on NVIDIA's graphics without a llama-server" do
    models = checks(nvidia: true)
    FakePodman.pull(@bin, image)
    out = run(:llama, models)
    assert_includes out, "✗ On NVIDIA's graphics, the model runs on llama.cpp's llama-server, which isn't installed."
    assert_includes out, "\n      sudo apt install llama.cpp-tools libggml0-backend-vulkan\n"
  end

  it "finds dictation's whisper-cli, or prints the apt line for it" do
    out = run(:whisper)
    assert_includes out, "✗ Dictation runs on whisper.cpp, which isn't installed."
    assert_includes out, "\n      sudo apt install whisper.cpp libggml0-backend-vulkan\n"
    path = apt('whisper-cli')
    assert_equal "✓ whisper-cli, #{path}, which dictation runs on\n", run(:whisper)
  end
end
