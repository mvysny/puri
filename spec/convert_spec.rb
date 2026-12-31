# frozen_string_literal: true

require 'spec_helper'
require 'open3'
require 'tmpdir'
require 'yaml'

# What of flatpak/convert.sh shows without the bundle: how it calls flatpak-spawn and pandoc, here
# two stubs. That the sandbox holds and pandoc reads a file shows only in the bundle.
RSpec.describe 'flatpak/convert.sh' do
  script = File.expand_path('../flatpak/convert.sh', __dir__)

  around { |example| Dir.mktmpdir { |dir| (@dir = dir) && example.run } }

  # @param name [String] an executable to put in the scratch folder
  # @param code [String] sh
  # @return [String] its path
  def install(name, code)
    File.join(@dir, name).tap do |path|
      File.write(path, "#!/bin/sh\n#{code}\n")
      File.chmod(0o755, path)
    end
  end

  it 'hands the format to itself in a sandbox with no network and an empty environment' do
    install('flatpak-spawn', 'printf "%s\n" "$@"')
    out, status = Open3.capture2e({ 'PATH' => "#{@dir}:#{ENV.fetch('PATH')}" }, script, 'epub')
    assert status.success?, out
    options, command = out.lines(chomp: true).slice_before('env').to_a
    assert_equal %w[--directory=/ --no-network --sandbox --watch-bus], options.sort
    assert_equal ['env', '-i', 'PATH=/usr/bin', script, '--inside', 'epub'], command
  end

  it 'has pandoc convert the format, and says that time or memory ran out, or else what pandoc said' do
    pandoc = install('pandoc', 'echo "$@"; cat; echo "pandoc: a reason" >&2; exit $CODE')
    inside = install('inside', File.read(script).sub('/app/libexec/pandoc', pandoc))
    { 124 => true, 137 => true, 251 => true, 63 => false, 1 => false, 139 => false }.each do |code, big|
      out, said, status = Open3.capture3({ 'CODE' => code.to_s }, inside, '--inside', 'epub', stdin_data: 'text')
      args = '+RTS -M1g -RTS --sandbox -f epub -t gfm --wrap=none'
      assert_equal ["#{args}\ntext", code], [out, status.exitstatus]
      assert_equal big, said.include?('too big for Puri to read'), said
      assert_equal !big, said.include?('pandoc: a reason'), said
    end
  end

  # Not too early either: a sheet of 60,000 rows took about 20 s, and a slower computer needs longer.
  it 'gives a big file time, but gives up before pikuri-extractors does' do
    grace, limit = File.read(script).match(/timeout --foreground --kill-after=(\d+) (\d+) /).captures.map(&:to_i)
    assert_operator limit, :>=, 120
    assert_operator limit + grace, :<, Puri::Core::PikuriCore::BUNDLED.class::CONVERT_TIMEOUT.to_i
  end

  it 'is installed where Puri looks for it, and pandoc where it looks for that' do
    manifest = YAML.load_file(File.expand_path('../flatpak/io.github.mvysny.Puri.yml', __dir__))
    commands = manifest['modules'].grep(Hash).flat_map { _1['build-commands'].to_a }
    path, = Puri::Core::PikuriCore::BUNDLED.send(:converter_argv, 'docx')
    assert_includes commands, "install -Dm755 convert.sh #{path}"
    assert_includes commands, "install -Dm755 bin/pandoc #{File.read(script)[%r{/app/\S+/pandoc}]}"
  end
end
