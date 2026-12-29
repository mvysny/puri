# frozen_string_literal: true

module Puri
  module Setup
    # Whether whisper.cpp's `whisper-cli` is installed, which dictation runs on (`D_model_server`):
    #
    #   Whisper.new.check(terminal)   # ✓ whisper-cli, /usr/bin/whisper-cli, which dictation runs on
    #                                 # ✗ Dictation runs on whisper.cpp, which isn't installed. …
    #
    # The ✗ comes with its apt line, as {Packages} prints it: the setup never sudoes.
    class Whisper
      # @return [Array<String>] what installs it, and puts it on the graphics
      PACKAGES = %w[whisper.cpp libggml0-backend-vulkan].freeze

      # @param env [#[]] where `PATH` comes from
      def initialize(env: ENV)
        @path = env['PATH'].to_s
      end

      # @param terminal [Puri::Setup::Terminal]
      # @return [void]
      def check(terminal)
        cli = @path.split(File::PATH_SEPARATOR).map { File.join(_1, 'whisper-cli') }
                   .find { File.file?(_1) && File.executable?(_1) }
        return terminal.done("whisper-cli, #{Terminal.tilde(cli)}, which dictation runs on") if cli

        terminal.todo("Dictation runs on whisper.cpp, which isn't installed. Install it, then run bin/setup again:" \
                      "\n\n    sudo apt install #{PACKAGES.join(' ')}\n")
      end
    end
  end
end
