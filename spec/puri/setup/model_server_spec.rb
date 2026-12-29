# frozen_string_literal: true

require 'socket'
require_relative '../../support/fake_model_server'

RSpec.describe Puri::Setup::ModelServer do
  # @param body [String]
  # @param options [Hash{Symbol => Object}] {FakeModelServer}'s
  # @yieldparam server [FakeModelServer]
  # @return [void]
  def serving(body, **options)
    server = FakeModelServer.new(body, **options)
    yield server
  ensure
    server&.close
  end

  it 'serves what its list names, by id or alias, asking once with the key' do
    body = JSON.generate(data: [{ id: 'Ornith-1.5', aliases: ['ornith'] }, { id: 'Qwen3.5-4B' }])
    serving(body) do |fake|
      server = described_class.new("#{fake.url}/v1/", api_key: 'k3y')
      assert server.serves?('Ornith-1.5')
      assert server.serves?('ornith')
      refute server.serves?('Granite-4.2-3B')
      assert_equal %w[Ornith-1.5 Qwen3.5-4B], server.models
      assert_equal ['/v1/models Bearer k3y'], fake.requests
    end
  end

  it 'serves any model on a llama-server of one, but not on a router of one' do
    serving(FakeModelServer.single('SmolLM2-135M-Q4_K_M.gguf')) do |fake|
      assert described_class.new(fake.url).serves?('ggml-org/Qwen3.5-4B-GGUF:Q4_K_M')
      assert_equal ['/v1/models', '/props'], fake.requests, 'no key, no Authorization'
    end
    serving(FakeModelServer.router('Ornith-1.5')) do |fake|
      refute described_class.new(fake.url).serves?('Qwen3.5-4B')
    end
  end

  it 'names the one model a llama-server runs when the config names another' do
    qwen = 'ggml-org/Qwen3.5-4B-GGUF:Q4_K_M'
    [qwen, 'Qwen3.5-4B-Q4_K_M.gguf'].each do |id| # the image's listing, then apt's
      serving(FakeModelServer.single(id)) do |fake|
        server = described_class.new(fake.url)
        assert_nil server.instead_of(qwen), id
        assert_equal id, server.instead_of('ornith-ai/Ornith-1.5-35B-A3B-GGUF:Q4_K_M')
        assert_equal id, server.instead_of('ggml-org/Qwen3.5-4B-GGUF:Q8_0')
      end
    end
    serving(FakeModelServer.router('Ornith-1.5')) do |fake|
      assert_nil described_class.new(fake.url).instead_of('Qwen3.5-4B'), "a router's lack of one is serves?'s"
    end
  end

  it 'tries the key on a llama-server, which may list its models to anyone' do
    serving(FakeModelServer.single('Qwen3.5-4B-Q4_K_M.gguf'), key: 'k3y') do |fake|
      assert described_class.new(fake.url, api_key: 'k3y').serves?('any')
      err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new(fake.url).models }
      assert_equal 'it wants a key, and Puri has none for it', err.message
      err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new(fake.url, api_key: 'old').models }
      assert_equal 'it refused the key it was given', err.message
    end
    serving('', status: '401 Unauthorized') do |fake|
      err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new(fake.url).models }
      assert_equal 'it wants a key, and Puri has none for it', err.message
    end
  end

  it "says so when what answers doesn't speak HTTP" do
    server = TCPServer.new('127.0.0.1', 0)
    thread = Thread.new do
      client = server.accept
      client.gets("\r\n\r\n")
      client.write("SSH-2.0-OpenSSH_10.0\r\n")
      client.close
    end
    err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new("http://127.0.0.1:#{server.addr[1]}").models }
    assert_equal "what answers there isn't a web server", err.message
  ensure
    thread&.kill&.join
    server&.close
  end

  it "says why it can't ask" do
    port = TCPServer.open('127.0.0.1', 0) { _1.addr[1] }
    err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new("http://127.0.0.1:#{port}").models }
    assert_equal 'connection refused', err.message
    { 'box:8080' => "its address doesn't start with http:// or https://", 'http://my box' => "its address isn't one",
      '' => "its address doesn't start with http:// or https://" }.each do |url, why|
      assert_equal why, assert_raises(Puri::Setup::HttpServer::Error) { described_class.new(url).models }.message
    end
    serving('', status: '404 Not Found') do |fake|
      err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new(fake.url).models }
      assert_equal 'it answered 404 Not Found', err.message
    end
    serving('', loading: true) do |fake|
      err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new(fake.url).models }
      assert_equal "it's still loading its model, or downloading it", err.message
    end
    serving('<html>') do |fake|
      err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new(fake.url).models }
      assert_equal "its answer to /v1/models isn't JSON", err.message
    end
    serving('{"data": 3}') do |fake|
      err = assert_raises(Puri::Setup::HttpServer::Error) { described_class.new(fake.url).models }
      assert_equal 'its answer to /v1/models is no list of models', err.message
    end
  end
end
