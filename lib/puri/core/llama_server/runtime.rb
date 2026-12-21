# frozen_string_literal: true

require 'open3'

module Puri
  module Core
    class LlamaServer
      # What runs llama-server here (`D_embedded`): llama.cpp's own image in podman, whose Vulkan
      # reaches AMD's and Intel's graphics through `/dev/dri`, unless NVIDIA's driver is loaded,
      # which no image carries (`R_podman_gpu`); on NVIDIA, or without the image, a llama-server on
      # `PATH`, apt's or the user's own.
      #
      #   runtime = Runtime.new
      #   runtime.command('/home/u/.cache/huggingface/hub')
      #   # => ["podman", "run", "--rm", "--pull", "never", "--replace", "--name", "puri-llama-server", …, IMAGE]
      #   # or ["/usr/bin/llama-server"]; llama-server's own arguments follow either
      #   runtime.pull   # bin/setup's, once the user said yes
      #
      # {LlamaServer} asks before each start of its child, so an image pulled since, or a
      # llama-server installed since, serves without restarting Puri.
      #
      # == Implementation details
      #
      # The container shares the box's network, so `--host 127.0.0.1` is the box's loopback; takes
      # the key from podman's environment, off both command lines; and reads the hub cache, mounted
      # read-only at its own path (`R_llama_cpp_image`). `--pull never`, since a download is the
      # setup's to ask about. A podman client killed outright leaves its container serving, and
      # `--replace` stops it at the next start.
      #
      # Immutable.
      class Runtime
        # Raised by {#command} when nothing here runs llama-server, its message the user's to read.
        class Error < StandardError; end

        # llama.cpp's `server-vulkan`, b13559 of 2026-12-21, pinned by its manifest list's digest:
        # llama.cpp moves only with Puri, on every architecture the image has.
        #
        # @return [String]
        IMAGE = 'ghcr.io/ggml-org/llama.cpp@sha256:53f16bfc104bf75dbb5744b585b934e52a5cd084662b175a6d616f692a42c245'

        # @return [Integer] what {IMAGE} downloads on x86-64, its layers compressed; 924 MB unpacked
        IMAGE_BYTES = 322_018_831

        # @return [String] Desktop's container; Puri Web on the same box needs a name of its own
        NAME = 'puri-llama-server'

        # @return [String] there while NVIDIA's own driver is loaded, its open kernel module too
        NVIDIA = '/proc/driver/nvidia/version'

        # @return [String] the graphics' device nodes, missing on a box without any
        DRI = '/dev/dri'

        # @param name [String] the container's
        # @param env [#[]] where `PATH` comes from
        # @param podman [Array<String>] what runs podman; specs run a stand-in
        # @param nvidia [String] see {NVIDIA}
        # @param dri [String] see {DRI}
        def initialize(name: NAME, env: ENV, podman: %w[podman], nvidia: NVIDIA, dri: DRI)
          @name = name
          @path = env['PATH'].to_s
          @podman = podman.dup.freeze
          @nvidia = nvidia
          @dri = dri
          freeze
        end

        # @return [Boolean] whether NVIDIA's driver is loaded, so that the model runs on a
        #   llama-server of the host's
        def nvidia? = File.exist?(@nvidia)

        # @return [Boolean] whether podman is installed
        def podman? = !which(@podman.first).nil?

        # @return [Boolean] whether podman has {IMAGE}; false without podman
        def image?
          _out, status = Open3.capture2e(*@podman, 'image', 'exists', IMAGE)
          status.success?
        rescue SystemCallError
          false
        end

        # Downloads {IMAGE}, podman printing its progress and any error on this process's own
        # output.
        #
        # @return [Boolean] whether podman has it now
        def pull = system(*@podman, 'pull', IMAGE) == true

        # @return [String, nil] the first llama-server on `PATH`; nil when there's none
        def llama_server = which('llama-server')

        # @param hub [String] the hub cache's directory, {Puri::Core::HubCache#root}
        # @return [Array<String>] what runs llama-server, its arguments to follow
        # @raise [Puri::Core::LlamaServer::Runtime::Error] when nothing here does
        def command(hub)
          run('--replace', '--name', @name, '--network', 'host', '-e', 'LLAMA_API_KEY', '-e', "LLAMA_CACHE=#{hub}",
              '-v', "#{hub}:#{hub}:ro,z")
        end

        # What llama-server's `--list-devices` runs through, beside a model being served: a
        # container of no name, which replaces none.
        #
        # @return [Array<String>]
        # @raise [Puri::Core::LlamaServer::Runtime::Error] when nothing here runs llama-server
        def devices_command = run('--network', 'none')

        private

        # @param flags [Array<String>] podman's, for the container
        # @return [Array<String>]
        # @raise [Puri::Core::LlamaServer::Runtime::Error]
        def run(*flags)
          if !nvidia? && image?
            return [*@podman, 'run', '--rm', '--pull', 'never', *flags, *(['--device', @dri] if File.exist?(@dri)),
                    IMAGE]
          end

          path = llama_server
          return [path] if path
          if nvidia?
            raise Error, "On NVIDIA's graphics, Puri runs its model on llama-server, which isn't installed. " \
                         "#{Puri::SETUP}, run in a terminal, says how to install it."
          end

          raise Error, "Puri has nothing to run its model on: podman has no llama.cpp image, and there's no " \
                       "llama-server. #{Puri::SETUP}, run in a terminal, sets one up."
        end

        # @param name [String] a command, or a path to one
        # @return [String, nil] its path, as `PATH` finds it; nil when it's not there
        def which(name)
          paths = name.include?('/') ? [name] : @path.split(File::PATH_SEPARATOR).map { File.join(_1, name) }
          paths.find { File.file?(_1) && File.executable?(_1) }
        end
      end
    end
  end
end
