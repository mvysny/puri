# frozen_string_literal: true

require 'stringio'
require 'tmpdir'

RSpec.describe Puri::Setup::Converter do
  around do |example|
    Dir.mktmpdir('puri-converter') do |dir|
      @dir = dir
      example.run
    end
  end

  # @param name [String] a command to put on the PATH
  # @return [String] its path
  def install(name)
    path = File.join(@dir, name)
    File.write(path, "#!/bin/sh\n")
    File.chmod(0o755, path)
    path
  end

  it 'finds podman, or docker in its place, or warns with the apt line, asking nothing of the user' do
    out = StringIO.new
    terminal = Puri::Setup::Terminal.new(input: StringIO.new, output: out)
    check = lambda do
      out.truncate(out.rewind)
      described_class.new(env: { 'PATH' => "/nonexistent:#{@dir}" }).check(terminal)
      out.string.gsub(/\n {2}(?=\S)/, ' ')
    end

    said = check.call
    assert said.start_with?("! Without podman, Puri can't read an office file"), said
    assert_includes said, "\n      sudo apt install podman\n"
    assert_includes (docker = install('docker')) && check.call, "✓ docker, #{docker}, which reads the office files"
    assert_includes (podman = install('podman')) && check.call, "✓ podman, #{podman}, which reads the office files"
    assert_equal 0, terminal.todos
  end
end
