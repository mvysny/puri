# frozen_string_literal: true

require 'fileutils'
require 'rbconfig'

# A podman for {Puri::Core::LlamaServer::Runtime}'s specs: `image exists` finds what {.pull} or
# its own `pull` listed, and `run` prints its arguments, then runs `llama-server` from its own
# folder with what follows the image, as the image's entrypoint would. A `pull-fails` file beside
# it fails the next `pull`.
#
#   podman = FakePodman.install(dir)
#   FakePodman.pull(dir, Puri::Core::LlamaServer::Runtime::IMAGE)
#   Puri::Core::LlamaServer::Runtime.new(podman: [podman], env: { 'PATH' => '' }, nvidia: '/none')
module FakePodman
  # @return [String] the script, its images in `images` beside it
  SCRIPT = <<~'RUBY'
    dir = File.dirname(__FILE__)
    images = File.exist?("#{dir}/images") ? File.readlines("#{dir}/images", chomp: true) : []
    exit(images.include?(ARGV[2]) ? 0 : 1) if ARGV[0, 2] == %w[image exists]
    if ARGV[0] == 'pull'
      abort "Error: initializing source docker://#{ARGV[1]}: no route to host" if File.exist?("#{dir}/pull-fails")
      File.write("#{dir}/images", "#{ARGV[1]}\n", mode: 'a')
      exit
    end
    abort "podman: #{ARGV.join(' ')}?" unless ARGV[0] == 'run'
    $stdout.sync = true
    puts "podman #{ARGV.join(' ')}"
    image = ARGV.index { images.include?(_1) } or abort 'Error: image not known'
    exec("#{dir}/llama-server", *ARGV.drop(image + 1))
  RUBY

  # @param dir [String] where it goes; a `run` execs `dir/llama-server`
  # @return [String] its path
  def self.install(dir)
    path = File.join(dir, 'podman')
    File.write(path, "#!#{RbConfig.ruby} --disable=gems,rubyopt\n#{SCRIPT}")
    File.chmod(0o755, path)
    path
  end

  # @param dir [String] where {.install} put it
  # @param image [String]
  # @return [void]
  def self.pull(dir, image) = File.write(File.join(dir, 'images'), "#{image}\n", mode: 'a')
end
