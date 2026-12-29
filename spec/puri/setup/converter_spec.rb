# frozen_string_literal: true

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
    check = -> { described_class.new(env: { 'PATH' => "/nonexistent:#{@dir}" }, sandboxed: false).check }
    assert_equal 'note', check.call.state
    assert_includes check.call.text, "Without podman, Puri can't read an office file"
    assert_includes check.call.text, "\n    sudo apt install podman\n"
    docker = install('docker')
    assert_includes check.call.text, "docker, #{docker}, which reads the office files"
    podman = install('podman')
    assert_includes check.call.text, "podman, #{podman}, which reads the office files"
    assert_equal 'done', check.call.state
  end

  it 'names nothing to install in a Flatpak, which would not see it' do
    install('podman')
    check = described_class.new(env: { 'PATH' => @dir }, sandboxed: true).check
    assert_equal 'note', check.state
    assert_includes check.text, "Puri can't yet read an office file"
    refute_match(/podman|apt/, check.text)
  end
end
