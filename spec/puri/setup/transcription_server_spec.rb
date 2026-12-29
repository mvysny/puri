# frozen_string_literal: true

require_relative '../../support/fake_model_server'

RSpec.describe Puri::Setup::TranscriptionServer do
  # @param status [String]
  # @param api_key [String, nil]
  # @return [String, nil] why it would take no clip
  def refusal(status, api_key: nil)
    server = FakeModelServer.new('', status:)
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
    assert_nil refusal('200 OK'), 'whisper-server 1.8 answers its errors so'
  end

  it 'says what is wrong with the key, the path or the server' do
    assert_equal 'it wants a key, and Puri has none for it', refusal('401 Unauthorized')
    assert_equal 'it refused the key it was given', refusal('401 Unauthorized', api_key: 'k3y')
    assert_equal 'it has no /v1/audio/transcriptions', refusal('404 Not Found')
    assert_equal 'it answered 503 Service Unavailable', refusal('503 Service Unavailable')
  end

  if ENV['WHISPER_URL']
    it 'tries a real whisper-server' do
      assert_nil described_class.new(ENV['WHISPER_URL']).try('whisper-1')
    end
  end
end
