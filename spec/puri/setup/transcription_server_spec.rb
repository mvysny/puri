# frozen_string_literal: true

require_relative '../../support/fake_model_server'

RSpec.describe Puri::Setup::TranscriptionServer do
  # @param status [String]
  # @param body [String]
  # @param api_key [String, nil]
  # @param location [String, nil]
  # @return [String, nil] why it would take no clip
  def refusal(status, body = '', api_key: nil, location: nil)
    server = FakeModelServer.new(body, status:, location:)
    described_class.new(server.url, api_key:).try('whisper-1')
    assert_equal ["/v1/audio/transcriptions#{" Bearer #{api_key}" if api_key}"], server.requests
    nil
  rescue Puri::Setup::HttpServer::Error => e
    e.message
  ensure
    server&.close
  end

  it 'takes a server that misses only the clip for one that works' do
    assert_nil refusal('400 Bad Request')
    assert_nil refusal('422 Unprocessable Content', api_key: 'k3y')
    assert_nil refusal('200 OK', %({"error":"no 'file' field in the request"})), 'whisper-server 1.8 answers so'
    assert_nil refusal('500 Internal Server Error', '{"error":{"message":"no such file","code":500}}')
  end

  it 'says what is wrong with the key, the path or the server' do
    assert_equal 'it wants a key, and Puri has none for it', refusal('401 Unauthorized')
    assert_equal 'it refused the key it was given', refusal('401 Unauthorized', api_key: 'k3y')
    assert_equal 'it has no /v1/audio/transcriptions', refusal('404 Not Found')
    assert_equal 'it answered 503 Service Unavailable', refusal('503 Service Unavailable')
    assert_equal 'it answered 503 Service Unavailable', refusal('503 Service Unavailable', '{"error":"loading"}')
    assert_equal 'it answered 500 Internal Server Error', refusal('500 Internal Server Error', '<html>Oops</html>')
  end

  it 'takes no redirect, which a clip would not follow, and says where it points' do
    assert_equal 'it answered 301 Moved Permanently, a redirect to https://box/v1/audio/transcriptions',
                 refusal('301 Moved Permanently', '<html>301</html>', location: 'https://box/v1/audio/transcriptions')
    assert_equal 'it answered 307 Temporary Redirect', refusal('307 Temporary Redirect')
  end

  it 'takes no web page, which would be typed for what the user said' do
    ['<html>Welcome to nginx!</html>', '', '"hello"'].each do |body|
      assert_equal "its answer to /v1/audio/transcriptions isn't a transcription server's", refusal('200 OK', body)
    end
  end

  if ENV['WHISPER_URL']
    it 'tries a real whisper-server' do
      assert_nil described_class.new(ENV['WHISPER_URL']).try('whisper-1')
    end
  end
end
