# frozen_string_literal: true

require 'tmpdir'

RSpec.describe Puri::Setup::Whisper do
  it 'finds whisper-cli, or has the apt line for it' do
    Dir.mktmpdir('puri-whisper') do |dir|
      whisper = described_class.new(env: { 'PATH' => dir })
      assert whisper.check.to_protocol.todo?
      assert_includes whisper.check.text, "Dictation runs on whisper.cpp, which isn't installed."
      assert_includes whisper.check.text, "\n    sudo apt install whisper.cpp libggml0-backend-vulkan\n"

      path = File.join(dir, 'whisper-cli')
      File.write(path, "#!/bin/sh\n")
      File.chmod(0o755, path)
      assert_equal 'done', whisper.check.state
      assert_equal "whisper-cli, #{path}, which dictation runs on", whisper.check.text
    end
  end
end
