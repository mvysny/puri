# frozen_string_literal: true

require 'stringio'
require 'tmpdir'

RSpec.describe Puri::Setup::Whisper do
  around do |example|
    Dir.mktmpdir('puri-whisper') do |dir|
      @dir = dir
      example.run
    end
  end

  # @return [String] what it printed, each message on one line, as the terminal wrapped it
  def check
    out = StringIO.new
    described_class.new(env: { 'PATH' => @dir }).check(Puri::Setup::Terminal.new(input: StringIO.new, output: out))
    out.string.gsub(/\n {2}(?=\S)/, ' ')
  end

  it 'finds whisper-cli, or prints the apt line for it' do
    out = check
    assert_includes out, "✗ Dictation runs on whisper.cpp, which isn't installed."
    assert_includes out, "\n      sudo apt install whisper.cpp libggml0-backend-vulkan\n"

    path = File.join(@dir, 'whisper-cli')
    File.write(path, "#!/bin/sh\n")
    File.chmod(0o755, path)
    assert_equal "✓ whisper-cli, #{path}, which dictation runs on\n", check
  end
end
