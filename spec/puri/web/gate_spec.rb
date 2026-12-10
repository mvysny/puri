# frozen_string_literal: true

require 'rack/test'

RSpec.describe Puri::Web::Gate do
  include Rack::Test::Methods

  let(:password) { 'a long passphrase' }
  let(:app) { described_class.new(->(_env) { [200, { 'content-type' => 'text/plain' }, ['inside']] }, password:) }

  # @return [String, nil] the auth cookie the last response set, as its Set-Cookie line
  def set_cookie = Array(last_response.headers['set-cookie']).join("\n")[/^auth=.*$/]

  it 'asks for the password with the browser’s own prompt' do
    get '/'
    assert_equal 401, last_response.status
    assert_equal 'Basic realm="Puri"', last_response.headers['www-authenticate']
  end

  it 'admits the password under any user name, and leaves a cookie that admits the browser from then on' do
    basic_authorize 'whoever', password
    get '/'
    assert_equal 'inside', last_response.body
    assert_match(%r{\Aauth=\d+\.\h{64}; path=/; max-age=7776000; httponly; samesite=lax\z}, set_cookie)

    cookie = set_cookie[/\Aauth=[^;]+/]
    header 'Authorization', nil
    header 'Cookie', cookie
    get '/'
    assert_equal 'inside', last_response.body
  end

  it 'refuses a wrong password, and a cookie signed with another' do
    basic_authorize 'x', 'wrong'
    get '/'
    assert_equal 401, last_response.status

    header 'Authorization', nil
    header 'Cookie', "auth=#{described_class.new(nil, password: 'another').mint(Time.now.to_i)}"
    get '/'
    assert_equal 401, last_response.status
  end

  it 'refuses an expired cookie, and renews one past half its life' do
    gate = described_class.new(nil, password:)
    now = Time.now.to_i
    assert_nil gate.verify(gate.mint(now - described_class::WINDOW - 1), now)

    header 'Cookie', "auth=#{gate.mint(now - (described_class::WINDOW / 2) - 60)}"
    get '/'
    assert_equal 'inside', last_response.body
    refute_nil set_cookie

    header 'Cookie', "auth=#{gate.mint(now)}"
    get '/'
    assert_nil set_cookie
  end

  it 'makes the cookie Secure behind an HTTPS proxy on loopback, and only there' do
    basic_authorize 'x', password
    get '/', {}, 'HTTP_X_FORWARDED_PROTO' => 'https', 'REMOTE_ADDR' => '127.0.0.1'
    assert_includes set_cookie, '; secure'

    get '/', {}, 'HTTP_X_FORWARDED_PROTO' => 'https', 'REMOTE_ADDR' => '192.0.2.7'
    refute_includes set_cookie, '; secure'
  end

  it "scopes the cookie to Mount's path, so no other app on the name gets it" do
    basic_authorize 'x', password
    get '/', {}, 'SCRIPT_NAME' => '/puri'
    assert_includes set_cookie, '; path=/puri;'
  end

  it 'refuses to stand with no password' do
    assert_raises(ArgumentError) { described_class.new(nil, password: '') }
  end
end
