# frozen_string_literal: true

module Puri
  module Core
    # Hugging Face's hub cache, where Puri looks for the model whisper-cli runs on:
    #
    #   cache = HubCache.new
    #   cache.file('ggerganov/whisper.cpp:ggml-small.bin')  # => ".../snapshots/5359…/ggml-small.bin"
    #   cache.file('ggerganov/whisper.cpp:ggml-base.bin')   # => nil: not downloaded
    #
    # The layout is `huggingface_hub`'s: `models--<org>--<repo>/refs/main` names a commit, and
    # `snapshots/<commit>/<file>` links to the file's blob (`R_hub_cache`).
    #
    # Immutable.
    class HubCache
      # One file of a repo, `org/repo:file`: whisper.cpp's repo has no quant tags, a quant being
      # part of the file's name.
      #
      # @return [Regexp]
      FILE_MODEL = %r{\A[^/\s:]+/[^/\s:]+:[^/\s]+\z}

      # @return [String] the cache's directory, perhaps missing
      attr_reader :root

      # @param env [#[]] where `LLAMA_CACHE`, `HF_HUB_CACHE`, `HF_HOME`, `XDG_CACHE_HOME` and `HOME`
      #   come from, in that order, as llama.cpp reads them; specs pass their own
      def initialize(env: ENV)
        @root = HubCache.root(env)
        freeze
      end

      # @param env [#[]]
      # @return [String]
      def self.root(env)
        return env['LLAMA_CACHE'] unless env['LLAMA_CACHE'].to_s.empty?
        return env['HF_HUB_CACHE'] unless env['HF_HUB_CACHE'].to_s.empty?
        return File.join(env['HF_HOME'], 'hub') unless env['HF_HOME'].to_s.empty?

        cache = env['XDG_CACHE_HOME'].to_s.empty? ? File.join(env['HOME'] || Dir.home, '.cache') : env['XDG_CACHE_HOME']
        File.join(cache, 'huggingface', 'hub')
      end

      # @param model [String] matching {FILE_MODEL}
      # @return [String, nil] its path; nil when it isn't downloaded
      def file(model)
        repo, name = model.split(':', 2)
        dir = snapshot(repo) or return nil
        path = File.join(dir, name)
        File.file?(path) ? path : nil
      end

      # @param repo [String] `org/repo`
      # @return [String] the repo's folder in the cache, perhaps missing
      def repo_dir(repo) = File.join(@root, "models--#{repo.sub('/', '--')}")

      private

      # @param repo [String] `org/repo`
      # @return [String, nil] the snapshot `refs/main` names, when it exists
      def snapshot(repo)
        base = repo_dir(repo)
        dir = File.join(base, 'snapshots', File.read(File.join(base, 'refs', 'main')).strip)
        File.directory?(dir) ? dir : nil
      rescue Errno::ENOENT, Errno::ENOTDIR
        nil
      end
    end
  end
end
