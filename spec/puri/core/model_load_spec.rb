# frozen_string_literal: true

require 'socket'
require_relative '../../support/fake_model_server'
require_relative '../../support/fake_router'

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

  context 'on a router' do
    let(:router) { FakeRouter.new('Ornith-1.5') }
    let(:shown) { [] }

    after { router.close }

    # @param model [String]
    # @yieldparam percent [Integer, nil] each it shows
    # @return [void]
    def load_model(model = 'Ornith-1.5')
      described_class.new("#{router.url}/v1", model:, api_key: 'k3y').wait(cancellable) do |percent|
        shown << percent
        yield percent if block_given?
      end
    end

    it 'has it load the model, showing how much it has downloaded' do
      router.progress = { 'a.gguf' => { done: 1, total: 6 }, 'b.gguf' => { done: 2, total: 2 } }
      load_model do |percent|
        next unless percent

        router.progress = nil
        router.finish
      end
      assert_equal [nil, 37], shown.first(2)
      assert_equal ['/health', '/v1/models Bearer k3y'], router.requests.first(2)
      assert_equal 1, router.requests.count('/props?model=Ornith-1.5 Bearer k3y')
    end

    it 'raises when the router fails to load it' do
      error = assert_raises(described_class::Error) { load_model { router.fail } }
      assert_equal "the server at #{router.url} couldn't load Ornith-1.5 (model name=Ornith-1.5 failed to load). " \
                   'Its log says why.', error.message
    end

    it 'asks again when a proxy drops the request during the load' do
      load_model do
        router.drop
        router.finish
      end
      assert_equal(2, router.requests.count { _1.start_with?('/props') })
    end

    it 'stops waiting on a cancel, raising nothing' do
      load_model { cancellable.cancel! }
      assert_equal [nil], shown
    end

    it 'asks nothing for a model that is loaded, or that it lacks' do
      load_model('Nope')
      load_model { router.finish }
      shown.clear
      load_model('alias')
      assert_empty shown
      assert_equal(1, router.requests.count { _1.start_with?('/props') })
    end
  end

  it 'leaves a router that loads no model by itself to the turn' do
    router = FakeRouter.new('Ornith-1.5', autoload: false)
    waited = 0
    described_class.new(router.url, model: 'Ornith-1.5').wait(cancellable) { waited += 1 }
    assert_equal 1, waited
  ensure
    router&.close
  end
end
