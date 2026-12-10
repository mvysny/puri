# frozen_string_literal: true

require 'rack/test'

RSpec.describe Puri::Web::Mount do
  include Rack::Test::Methods

  let(:app) do
    inner = ->(env) { [200, { 'content-type' => 'text/plain' }, ["#{env['SCRIPT_NAME']}|#{env['PATH_INFO']}"]] }
    described_class.new(inner, '/puri')
  end

  it 'moves its path into SCRIPT_NAME' do
    get '/puri/c/42'
    assert_equal '/puri|/c/42', last_response.body
    get '/puri'
    assert_equal '/puri|', last_response.body
  end

  it 'refuses a path outside it, naming the tailscale serve that keeps it' do
    get '/c/42'
    assert_equal 404, last_response.status
    assert_includes last_response.body, 'tailscale serve --bg --set-path /puri http://127.0.0.1:<port>/puri'
    get '/purify'
    assert_equal 404, last_response.status
  end
end
