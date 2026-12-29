# frozen_string_literal: true

require 'json'
require 'socket'

# A model server on 127.0.0.1, answering any request with the model list it's given, in the shapes
# `R_llama_models` recorded; `/props` refuses a wrong key, and every path says 503 while it's
# {#loading} (`R_llama_loading`):
#
#   server = FakeModelServer.new(FakeModelServer.router('Ornith-1.5', 'Qwen3.5-4B'))
#   Puri::Setup::ModelServer.new("#{server.url}/v1", api_key: 'k3y').serves?('Ornith-1.5')   # => true
#   server.requests   # => ["/v1/models Bearer k3y"]
#   server.close
class FakeModelServer
  # @return [String] where it listens
  attr_reader :url

  # @return [Boolean] whether it's still loading its model
  attr_accessor :loading

  # @return [Array<String>] each request's path, its key after it
  attr_reader :requests

  # @param ids [Array<String>]
  # @return [String] a llama.cpp router's list
  def self.router(*ids)
    JSON.generate(object: 'list',
                  data: ids.map { { id: _1, aliases: [], owned_by: 'llamacpp', status: { value: 'unloaded' } } })
  end

  # @param id [String]
  # @return [String] a llama-server's of one model, which answers to any name
  def self.single(id) = JSON.generate(object: 'list', data: [{ id:, aliases: [], owned_by: 'llamacpp' }])

  # @param body [String]
  # @param status [String]
  # @param key [String, nil] the one `/props` asks for; nil for none
  # @param loading [Boolean]
  # @param location [String, nil] where a redirect's `status` points
  def initialize(body, status: '200 OK', key: nil, loading: false, location: nil)
    @requests = []
    @key = key
    @loading = loading
    @location = location
    @server = TCPServer.new('127.0.0.1', 0)
    @url = "http://127.0.0.1:#{@server.addr[1]}"
    @thread = Thread.new { loop { serve(@server.accept, body, status) } }
  end

  # @return [void]
  def close
    @thread.kill.join
    @server.close
  end

  private

  # @param client [TCPSocket]
  # @param body [String]
  # @param status [String]
  # @return [void]
  def serve(client, body, status)
    path = client.gets.to_s.split[1]
    key = nil
    length = 0
    while (line = client.gets) && line != "\r\n"
      key = line[/\AAuthorization: (.+)\r\n\z/i, 1] || key
      length = line[/\AContent-Length: (\d+)/i, 1]&.to_i || length
    end
    client.read(length) # or closing resets the connection, and the answer is lost
    @requests << [path, key].compact.join(' ')
    if @loading
      status = '503 Service Unavailable'
      body = '{"error":{"message":"Loading model","type":"unavailable_error","code":503}}'
    elsif path == '/props' && @key && key != "Bearer #{@key}"
      status = '401 Unauthorized'
    end
    client.write("HTTP/1.1 #{status}\r\n")
    client.write("Location: #{@location}\r\n") if @location
    client.write("Content-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
  ensure
    client.close
  end
end
