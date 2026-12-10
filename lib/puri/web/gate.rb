# frozen_string_literal: true

require 'ipaddr'
require 'openssl'
require 'rack/auth/basic'
require 'rack/request'
require 'rack/utils'

module Puri
  module Web
    # The password in front of the whole app, its routes and its files alike: Rack middleware.
    #
    #   app = Gate.new(App.new(backend:, feed:), password: 'a long passphrase')
    #
    # A browser without the cookie meets the browser's own Basic prompt; any user name passes,
    # with the password. Passing it sets an HttpOnly cookie that admits the browser for {WINDOW},
    # renewed past halfway, so a phone in use never meets the prompt again. A home-screen app
    # keeps cookies of its own, apart from Safari's, so it asks once more.
    #
    # The cookie is signed with the password itself, so nothing is stored, and changing the
    # password logs every browser out:
    #
    #   auth=1775000000.9f86d081…   # <expiry>.<HMAC-SHA256(password, "auth|<expiry>")>
    #
    # It is `Secure` behind `tailscale serve`, which speaks HTTPS to the browser and HTTP to the
    # port: an `X-Forwarded-Proto: https` from loopback says so. From another address the header
    # is anyone's. Its path is {Mount}'s, so the browser sends it to no other app on the name.
    #
    # Thread-safe.
    class Gate
      # @return [String] what the browser's prompt names
      REALM = 'Puri'

      # @return [String] the cookie's name
      COOKIE = 'auth'

      # @return [Integer] how long a cookie admits a browser, in seconds
      WINDOW = 90 * 24 * 60 * 60

      # @return [Regexp] a cookie's shape: the expiry, a dot, the hex MAC
      TICKET = /\A(\d{1,12})\.(\h{64})\z/

      # @param app [#call] the Rack app behind it
      # @param password [String] the `[web]` table's, never empty
      # @raise [ArgumentError] for an empty password, which would admit anyone
      def initialize(app, password:)
        raise ArgumentError, 'the gate needs a password' if password.to_s.empty?

        @app = app
        @password = password
      end

      # @param env [Hash{String => Object}] the Rack environment
      # @return [Array(Integer, Hash{String => String}, Object)] the app's response, or 401
      def call(env)
        now = Time.now.to_i
        expiry = verify(Rack::Utils.parse_cookies(env)[COOKIE], now)
        if expiry
          response = @app.call(env)
          return expiry - now < WINDOW / 2 ? with_cookie(response, env, now) : response
        end

        # The app records the pass, so a 404 to the right password still earns the cookie.
        passed = false
        inner = lambda do |inner_env|
          passed = true
          @app.call(inner_env)
        end
        response = Rack::Auth::Basic.new(inner, REALM) { |_user, password| correct?(password) }.call(env)
        passed ? with_cookie(response, env, now) : response
      end

      # @param now [Integer] the unix time
      # @return [String] a cookie admitting a browser for {WINDOW} from `now`
      def mint(now)
        expiry = now + WINDOW
        "#{expiry}.#{mac(expiry)}"
      end

      # @param value [String, nil] a cookie as the browser sent it
      # @param now [Integer] the unix time
      # @return [Integer, nil] its expiry; nil for one malformed, expired or signed otherwise
      def verify(value, now)
        found = TICKET.match(value.to_s) or return nil
        expiry = found[1].to_i
        expiry if expiry > now && Rack::Utils.secure_compare(mac(expiry), found[2])
      end

      private

      # @param password [String] what the browser sent
      # @return [Boolean]
      def correct?(password) = Rack::Utils.secure_compare(@password, password.to_s)

      # @param response [Array(Integer, Hash{String => String}, Object)]
      # @param env [Hash{String => Object}]
      # @param now [Integer]
      # @return [Array(Integer, Hash{String => String}, Object)] `response`, a fresh cookie set
      def with_cookie(response, env, now)
        status, headers, body = response
        path = env['SCRIPT_NAME'].to_s.empty? ? '/' : env['SCRIPT_NAME']
        Rack::Utils.set_cookie_header!(headers, COOKIE, { value: mint(now), path:, max_age: WINDOW, httponly: true,
                                                          same_site: :lax, secure: https?(env) })
        [status, headers, body]
      end

      # @param env [Hash{String => Object}]
      # @return [Boolean] whether the browser speaks HTTPS: to Puma directly, or to a proxy on
      #   this machine
      def https?(env)
        return true if env['rack.url_scheme'] == 'https'

        env['HTTP_X_FORWARDED_PROTO'] == 'https' && loopback?(env['REMOTE_ADDR'])
      end

      # @param address [String, nil]
      # @return [Boolean]
      def loopback?(address)
        IPAddr.new(address.to_s).loopback?
      rescue IPAddr::Error
        false
      end

      # @param expiry [Integer]
      # @return [String] the hex MAC signing it
      def mac(expiry) = OpenSSL::HMAC.hexdigest('SHA256', @password, "#{COOKIE}|#{expiry}")
    end
  end
end
