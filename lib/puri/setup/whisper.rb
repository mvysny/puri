# frozen_string_literal: true

module Puri
  module Setup
    # Whether whisper.cpp's `whisper-cli` is installed, which dictation runs on (`D_model_server`):
    #
    #   Whisper.new.check.text   # => "whisper-cli, /usr/bin/whisper-cli, which dictation runs on"
    #                            # or "Dictation runs on whisper.cpp, which isn't installed. …"
    #
    # The latter comes with its apt line, as {Packages} prints it: the setup never sudoes.
    class Whisper
      # @return [Array<String>] what installs it, and puts it on the graphics
      PACKAGES = %w[whisper.cpp libggml0-backend-vulkan].freeze

      # @param env [#[]] where `PATH` comes from
      def initialize(env: ENV)
        @path = env['PATH'].to_s
      end

      # @return [Puri::Setup::Check]
      def check
        at = { id: 'whisper', about: 'dictation' }
        cli = @path.split(File::PATH_SEPARATOR).map { File.join(_1, 'whisper-cli') }
                   .find { File.file?(_1) && File.executable?(_1) }
        return Check.done("whisper-cli, #{Terminal.tilde(cli)}, which dictation runs on", **at) if cli

        Check.todo("Dictation runs on whisper.cpp, which isn't installed. To install it:" \
                   "\n\n    sudo apt install #{PACKAGES.join(' ')}\n", **at)
      end
    end
  end
end
