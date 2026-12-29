# frozen_string_literal: true

require 'socket'
require_relative '../../support/fake_model_server'

RSpec.describe Puri::Core::ModelLoad do
  let(:cancellable) { Pikuri::Agent::Control::Cancellable.new }

  # @param url [String]
  # @yield while it waits
  # @return [Boolean] whether there was a load to wait for
  def waited?(url)
    waited = false
    described_class.new(url).wait(cancellable) do
      waited = true
      yield if block_given?
    end
    waited
  end

  it 'waits while the server loads its model, asking it without the key' do
    server = FakeModelServer.new('{"status":"ok"}', loading: true)
    assert(waited?("#{server.url}/v1") { server.loading = false })
    assert_equal ['/health', '/health'], server.requests
    refute waited?(server.url), 'loaded'
  ensure
    server&.close
  end

  it 'stops waiting on a cancel, raising nothing' do
    server = FakeModelServer.new('', loading: true)
    assert(waited?(server.url) { cancellable.cancel! })
  ensure
    server&.close
  end

  it 'leaves any other answer, or none, to the turn' do
    server = FakeModelServer.new('upstream is down', status: '503 Service Unavailable')
    refute waited?(server.url), "a proxy's 503"
    port = TCPServer.open('127.0.0.1', 0) { _1.addr[1] }
    refute waited?("http://127.0.0.1:#{port}/v1"), 'refused'
    refute waited?('http://fake.invalid/v1')
    refute waited?(nil)
  ensure
    server&.close
  end
end
