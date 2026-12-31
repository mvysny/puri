# frozen_string_literal: true

require 'json'
require 'socket'

# An OpenAI-style model server on 127.0.0.1 that gives every question the same answer, streamed when
# the request asks for that; anything but a chat gets the list of its one model:
#
#   server = FakeChatServer.new('Hello from the fake model.')
#   server.url     # => "http://127.0.0.1:40123"
#   server.asked   # => ["hello", …], the user's messages it was sent, oldest first
#   server.close
class FakeChatServer
  # @return [String] the model it says it has
  MODEL = 'fake-model'

  # @return [String] where it listens
  attr_reader :url

  # @param answer [String]
  def initialize(answer)
    @answer = answer
    @asked = Thread::Queue.new
    @server = TCPServer.new('127.0.0.1', 0)
    @url = "http://127.0.0.1:#{@server.addr[1]}"
    @clients = ThreadGroup.new
    @thread = Thread.new { loop { @clients.add(Thread.new(@server.accept) { serve(_1) }) } }
  end

  # @return [Array<String>]
  def asked = Array.new(@asked.size) { @asked.pop.tap { |text| @asked << text } }

  # @return [void]
  def close
    [@thread, *@clients.list].each { _1.kill.join }
    @server.close
  end

  private

  # @param client [TCPSocket]
  # @return [void]
  def serve(client)
    path = client.gets.to_s.split[1].to_s
    length = 0
    while (line = client.gets) && line != "\r\n"
      length = line[/\AContent-Length: (\d+)/i, 1]&.to_i || length
    end
    request = client.read(length)
    if path.end_with?('/chat/completions')
      chat(client, JSON.parse(request))
    else
      respond(client, 'application/json', JSON.generate(object: 'list', data: [{ id: MODEL, object: 'model' }]))
    end
  ensure
    client.close
  end

  # @param client [TCPSocket]
  # @param request [Hash]
  # @return [void]
  def chat(client, request)
    content = request['messages'].reverse.find { _1['role'] == 'user' }&.fetch('content')
    @asked << (content.is_a?(Array) ? content.filter_map { _1['text'] }.join : content.to_s)
    head = { id: 'chat-1', model: MODEL, created: 0 }
    usage = { prompt_tokens: 1, completion_tokens: 1, total_tokens: 2 }
    message = { role: 'assistant', content: @answer }
    unless request['stream']
      return respond(client, 'application/json',
                     JSON.generate(**head, object: 'chat.completion', usage:,
                                           choices: [{ index: 0, message:, finish_reason: 'stop' }]))
    end
    chunks = [{ index: 0, delta: message, finish_reason: nil }, { index: 0, delta: {}, finish_reason: 'stop' }]
             .map { JSON.generate(**head, object: 'chat.completion.chunk', choices: [_1], usage:) }
    respond(client, 'text/event-stream', [*chunks, '[DONE]'].map { "data: #{_1}\n\n" }.join)
  end

  # @param client [TCPSocket]
  # @param type [String]
  # @param body [String]
  # @return [void]
  def respond(client, type, body)
    client.write("HTTP/1.1 200 OK\r\nContent-Type: #{type}\r\nContent-Length: #{body.bytesize}\r\n" \
                 "Connection: close\r\n\r\n#{body}")
  end
end
