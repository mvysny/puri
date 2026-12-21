# frozen_string_literal: true

require 'fileutils'
require 'rbconfig'
require 'shellwords'
require 'socket'

# A llama-server for {Puri::Core::LlamaServer}'s specs, run as its child: it prints its pid, its
# arguments and its key, then answers `/health` as llama-server does, 503 while the model loads
# and 200 once it has. spec/puri/core/llama_server_spec.rb runs the real one too.
#
#   FakeLlamaServer.download(cache)
#   runtime = FakeLlamaServer.runtime(dir)   # its llama-server on PATH, and no podman
#   server = Puri::Core::LlamaServer.new(FakeLlamaServer.embedded, cache:, runtime:)
#
# Its modes: `serve` loads for `load` seconds; `crash` says why and exits 1; `crash-while` crashes
# while `marker` names no file; `crash-once` does too, creating it, so the next one serves.
module FakeLlamaServer
  # @return [String] what {download} puts in the cache
  MODEL = 'ggml-org/Qwen3.5-4B-GGUF:Q4_K_M'

  # @return [String] run with `ruby -e`: mode, marker, load seconds, then llama-server's arguments
  SCRIPT = <<~'RUBY'
    require 'socket'
    mode, marker, load, *args = ARGV
    $stdout.sync = true
    puts "pid #{Process.pid}", "args #{args.join(' ')}", "key #{ENV.fetch('LLAMA_API_KEY', '')}"
    if mode == 'crash' || (mode == 'crash-while' && !File.exist?(marker)) ||
       (mode == 'crash-once' && !File.exist?(marker) && File.write(marker, ''))
      puts 'error: the model failed to load'
      exit 1
    end
    server = TCPServer.new('127.0.0.1', Integer(args[args.index('--port') + 1]))
    ready_at = Process.clock_gettime(Process::CLOCK_MONOTONIC) + Float(load)
    loop do
      client = server.accept
      nil while (line = client.gets) && line != "\r\n"
      ok = Process.clock_gettime(Process::CLOCK_MONOTONIC) >= ready_at
      body = ok ? '{"status":"ok"}' : '{"error":{"code":503,"message":"Loading model"}}'
      client.write("HTTP/1.1 #{ok ? '200 OK' : '503 Service Unavailable'}\r\nContent-Length: " \
                   "#{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
      client.close
    end
  RUBY

  # Puts a `llama-server` in `dir`.
  #
  # @param dir [String]
  # @param mode [String] `serve`, `crash`, `crash-while` or `crash-once`
  # @param marker [String] the file `crash-while` waits for and `crash-once` creates
  # @param load [Float] seconds `serve` answers 503
  # @return [String] its path
  def self.install(dir, mode = 'serve', marker: '', load: 0.3)
    script = File.join(dir, 'fake_llama_server.rb')
    File.write(script, SCRIPT)
    path = File.join(dir, 'llama-server')
    command = Shellwords.join([RbConfig.ruby, '--disable=gems,rubyopt', script, mode, marker, load.to_s])
    File.write(path, "#!/bin/sh\nexec #{command} \"$@\"\n")
    File.chmod(0o755, path)
    path
  end

  # @param dir [String] {.install}'s, on the runtime's `PATH` alone
  # @return [Puri::Core::LlamaServer::Runtime] which runs `dir`'s llama-server: no podman, no NVIDIA
  def self.runtime(dir)
    Puri::Core::LlamaServer::Runtime.new(env: { 'PATH' => dir }, podman: [File.join(dir, 'no-podman')],
                                         nvidia: File.join(dir, 'no-nvidia'))
  end

  # @return [Puri::Core::Config::EmbeddedServer] on a free port, its key `k3y`
  def self.embedded
    port = TCPServer.open('127.0.0.1', 0) { _1.addr[1] }
    Puri::Core::Config::EmbeddedServer.new(id: 'local', model: MODEL, port:, api_key: 'k3y')
  end

  # Puts {MODEL} in `cache`, as `-hf` leaves it.
  #
  # @param cache [Puri::Core::HubCache]
  # @return [void]
  def self.download(cache)
    base = File.join(cache.root, 'models--ggml-org--Qwen3.5-4B-GGUF')
    FileUtils.mkdir_p([File.join(base, 'snapshots', 'c0ffee'), File.join(base, 'refs')])
    File.write(File.join(base, 'snapshots', 'c0ffee', 'Qwen3.5-4B-Q4_K_M.gguf'), 'GGUF')
    File.write(File.join(base, 'refs', 'main'), 'c0ffee')
  end
end
