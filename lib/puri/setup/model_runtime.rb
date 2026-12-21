# frozen_string_literal: true

module Puri
  module Setup
    # What Puri's own models run on (`D_embedded`), checked, with what installs it: the chat model
    # on llama.cpp's image in podman, or on NVIDIA's graphics on a llama-server of the computer's
    # ({Puri::Core::LlamaServer::Runtime}), and dictation's on whisper.cpp's `whisper-cli`.
    #
    #   models = ModelRuntime.new
    #   models.llama(terminal)     # ✓ llama.cpp's image in podman, which runs the model
    #                              # or asks to download the image, and does once the user says yes
    #   models.whisper(terminal)   # ✗ Dictation runs on whisper.cpp, which isn't installed. …
    #
    # A missing package is a ✗ with its apt line, as {Packages} prints it: the setup never sudoes.
    class ModelRuntime
      # What installs a llama-server for NVIDIA's graphics: `llama.cpp-tools`, not the `llama.cpp`
      # metapackage, which also recommends `-tools-extra` and `python3-gguf`; Vulkan, the archive's
      # one GPU backend for NVIDIA (`R_llama_cpp_apt`).
      #
      # @return [Array<String>]
      NVIDIA_PACKAGES = %w[llama.cpp-tools libggml0-backend-vulkan].freeze

      # @return [Array<String>] what installs `whisper-cli`, and puts it on the graphics
      WHISPER_PACKAGES = %w[whisper.cpp libggml0-backend-vulkan].freeze

      # @param runtime [Puri::Core::LlamaServer::Runtime] the one Puri runs its model with
      # @param env [#[]] where `PATH` comes from, for `whisper-cli`
      def initialize(runtime: Core::LlamaServer::Runtime.new, env: ENV)
        @runtime = runtime
        @path = env['PATH'].to_s
      end

      # @param terminal [Puri::Setup::Terminal]
      # @return [void]
      def llama(terminal)
        return nvidia(terminal) if @runtime.nvidia?
        unless @runtime.podman?
          return terminal.todo(install("The model runs in podman, which isn't installed.#{meanwhile}", %w[podman]))
        end
        return terminal.done("llama.cpp's image in podman, which runs the model") if @runtime.image?

        size = Terminal.size(Core::LlamaServer::Runtime::IMAGE_BYTES)
        unless terminal.ask?("llama.cpp's image, which runs the model, isn't downloaded. Download it from GitHub, " \
                             "#{size}?")
          return terminal.todo("llama.cpp's image, which runs the model, isn't downloaded: bin/setup downloads it." \
                               "#{meanwhile}")
        end
        return terminal.done("llama.cpp's image in podman, which runs the model, downloaded") if @runtime.pull

        terminal.todo("llama.cpp's image didn't download: podman's message above says why.#{meanwhile}")
      end

      # @param terminal [Puri::Setup::Terminal]
      # @return [void]
      def whisper(terminal)
        cli = which('whisper-cli')
        return terminal.done("whisper-cli, #{Terminal.tilde(cli)}, which dictation runs on") if cli

        terminal.todo(install("Dictation runs on whisper.cpp, which isn't installed.", WHISPER_PACKAGES))
      end

      private

      # @param terminal [Puri::Setup::Terminal]
      # @return [void]
      def nvidia(terminal)
        if (path = @runtime.llama_server)
          return terminal.done("llama-server, #{Terminal.tilde(path)}, which runs the model on NVIDIA's graphics")
        end

        terminal.todo(install("On NVIDIA's graphics, the model runs on llama.cpp's llama-server, which isn't " \
                              'installed.', NVIDIA_PACKAGES))
      end

      # @return [String] what runs the model until the image does, as a sentence; empty for nothing
      def meanwhile
        path = @runtime.llama_server
        path ? " Until then, Puri runs it on #{Terminal.tilde(path)}." : ''
      end

      # @param problem [String] a sentence or two
      # @param packages [Array<String>]
      # @return [String]
      def install(problem, packages)
        "#{problem} Install it, then run bin/setup again:\n\n    sudo apt install #{packages.join(' ')}\n"
      end

      # @param name [String]
      # @return [String, nil] its path on `PATH`; nil when it's not there
      def which(name)
        @path.split(File::PATH_SEPARATOR).map { File.join(_1, name) }.find { File.file?(_1) && File.executable?(_1) }
      end
    end
  end
end
