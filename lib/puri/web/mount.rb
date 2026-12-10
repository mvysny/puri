# frozen_string_literal: true

module Puri
  module Web
    # Serves the app under one path, the `[web]` table's, so that one HTTPS name can carry other
    # apps beside Puri: Rack middleware, in front of {Gate}.
    #
    #   app = Mount.new(Gate.new(App.new(backend:, feed:), password:), '/puri')
    #
    #   GET /puri/c/42   # → the app, SCRIPT_NAME "/puri", PATH_INFO "/c/42"
    #   GET /puri        # → the app's "/"
    #   GET /c/42        # → 404, naming the proxy setting that drops the prefix
    #
    # The prefix moves into `SCRIPT_NAME`, which Sinatra's `url` prepends to every link the page
    # renders and {Gate} scopes its cookie by. A proxy has to send it on: `tailscale serve`
    # strips its mount point unless the target names it again.
    #
    # A request without the prefix is refused, never redirected to it, which would loop behind a
    # proxy that strips it.
    #
    # Immutable.
    class Mount
      # @param app [#call] the Rack app to mount
      # @param path [String] the prefix, `/puri`: absolute, no trailing slash
      def initialize(app, path)
        @app = app
        @path = path
        freeze
      end

      # @param env [Hash{String => Object}] the Rack environment
      # @return [Array(Integer, Hash{String => String}, Object)] the app's response, or a 404 for
      #   a path outside the prefix
      def call(env)
        path_info = env['PATH_INFO'].to_s
        rest = path_info.delete_prefix(@path)
        return outside unless rest.length < path_info.length && (rest.empty? || rest.start_with?('/'))

        @app.call(env.merge('SCRIPT_NAME' => "#{env['SCRIPT_NAME']}#{@path}", 'PATH_INFO' => rest))
      end

      private

      # @return [Array(Integer, Hash{String => String}, Array<String>)]
      def outside
        body = "Not found. Puri Web is served under #{@path}/ ([web] path in its config.toml). A proxy in " \
               "front that strips the prefix must put it back on its target:\n\n" \
               "    tailscale serve --bg --set-path #{@path} http://127.0.0.1:<port>#{@path}\n"
        [404, { 'content-type' => 'text/plain; charset=utf-8', 'x-content-type-options' => 'nosniff' }, [body]]
      end
    end
  end
end
