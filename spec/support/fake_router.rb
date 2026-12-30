# frozen_string_literal: true

require 'json'
require 'socket'

# A llama.cpp router on 127.0.0.1 with one model, as `R_llama_router_loading` recorded it: asking
# for the model's `/props` starts its load, and is answered once the spec ends it:
#
#   router = FakeRouter.new('Ornith-1.5')
#   router.progress = { 'https://hf/a.gguf' => { done: 1, total: 4 } }   # the load downloads
#   router.finish                                                        # or router.fail
#   router.drop                                                          # answers 504, still loading
#   router.requests   # => ["/health", "/v1/models Bearer k3y", "/props?model=Ornith-1.5 Bearer k3y"]
#   router.close
class FakeRouter
  # @return [String] where it listens
  attr_reader :url

  # @return [Hash{String => Hash}, nil] what the load has downloaded, by address
  attr_writer :progress

  # @param model [String]
  # @param status [String] the model's, at first
  # @param autoload [Boolean] whether a request loads the model
  def initialize(model, status: 'unloaded', autoload: true)
    @model = model
    @status = status
    @autoload = autoload
    @progress = nil
    @seen = Thread::Queue.new
    @answers = Thread::Queue.new
    @server = TCPServer.new('127.0.0.1', 0)
    @url = "http://127.0.0.1:#{@server.addr[1]}"
    @clients = ThreadGroup.new
    @thread = Thread.new { loop { @clients.add(Thread.new(@server.accept) { serve(_1) }) } }
  end

  # @return [Array<String>] each request's path so far, its key after it
  def requests = Array.new(@seen.size) { @seen.pop.tap { |seen| @seen << seen } }

  # @return [void]
  def finish = answer('loaded', '200 OK', {})

  # @return [void]
  def fail
    answer('unloaded', '500 Internal Server Error',
           { error: { code: 500, message: "model name=#{@model} failed to load", type: 'server_error' } })
  end

  # @return [void]
  def drop = answer('loading', '504 Gateway Timeout', {})

  # @return [void]
  def close
    [@thread, *@clients.list].each { _1.kill.join }
    @server.close
  end

  private

  # @param status [String] the model's from now on
  # @param line [String] the held request's status
  # @param json [Hash]
  # @return [void]
  def answer(status, line, json)
    @answers << [status, line, json]
  end

  # @param client [TCPSocket]
  # @return [void]
  def serve(client)
    path = client.gets.to_s.split[1]
    key = nil
    while (line = client.gets) && line != "\r\n"
      key = line[/\AAuthorization: (.+)\r\n\z/i, 1] || key
    end
    @seen << [path, key].compact.join(' ')
    status, json = respond(path)
    body = JSON.generate(json)
    client.write("HTTP/1.1 #{status}\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
  ensure
    client.close
  end

  # @param path [String]
  # @return [Array(String, Hash)] the status line's end, and the body
  def respond(path)
    case path
    when '/health' then ['200 OK', { status: 'ok' }]
    when '/v1/models'
      entry = { id: @model, aliases: ['alias'], owned_by: 'llamacpp', status: { value: @status }, progress: @progress }
      ['200 OK', { object: 'list', data: [entry.compact] }]
    else
      return ['400 Bad Request', { error: { message: 'model is not loaded' } }] unless @autoload

      @status = 'loading'
      @status, line, json = @answers.pop
      [line, json]
    end
  end
end
