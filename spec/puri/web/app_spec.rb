# frozen_string_literal: true

require 'rack/test'

RSpec.describe Puri::Web::App do
  include Rack::Test::Methods

  let(:feed) { Puri::Web::Feed.new(heartbeat: nil) }
  let(:backend) { Puri::Dummy::Backend.new(think: 0, pace: 0, title_delay: 0, seed: true) { |event| feed.deliver(event) } }
  let(:app) { described_class.new(backend:, feed:) }
  after do
    feed.close
    backend.close
  end

  # @param message [String]
  # @return [void]
  def wait_until(message)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 5
    until yield
      raise "timed out waiting until #{message}" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.005
    end
  end

  # @param fields [Hash{String => String}]
  # @return [Rack::MockResponse]
  def ask(fields) = post('/ask', fields, 'HTTP_ORIGIN' => 'http://example.org')

  it 'serves a new conversation, the list of earlier ones beside it, its own files only' do
    get '/'
    assert_equal 200, last_response.status
    assert_includes last_response.body, '<html lang="en" data-conversation="">'
    assert_includes last_response.body, 'class="conversation'
    assert_includes last_response.body, '<span id="status-model">Dummy</span>'
    assert_equal described_class::CONTENT_SECURITY_POLICY, last_response.headers['content-security-policy']
    assert_includes last_response.headers['content-security-policy'], "default-src 'self'"
    assert_equal 'no-referrer', last_response.headers['referrer-policy']
  end

  it 'serves its script, styles and manifest' do
    get '/js/app.js'
    assert_equal 200, last_response.status
    get '/manifest.webmanifest'
    assert_equal 'application/manifest+json', last_response.media_type
  end

  it 'starts a conversation from the first question, and renders it whole' do
    ask('conversation' => '', 'prompt' => 'how do I keep an avocado?')
    assert_equal 200, last_response.status
    id = last_response.body
    wait_until('the turn ends') { !backend.load_conversation(id).activity.running? }

    get "/c/#{id}"
    assert_includes last_response.body, %(data-conversation="#{id}")
    assert_includes last_response.body, '<p class="text">how do I keep an avocado?</p>'
    assert_includes last_response.body, 'class="block reply"'
  end

  it 'answers 404 for a conversation it does not hold' do
    get '/c/nope'
    assert_equal 404, last_response.status
    post '/cancel', { 'conversation' => 'nope' }, 'HTTP_ORIGIN' => 'http://example.org'
    assert_equal 404, last_response.status
    get '/events?conversation=nope'
    assert_equal 404, last_response.status
  end

  it 'refuses a blank question' do
    ask('conversation' => '', 'prompt' => '  ')
    assert_equal 422, last_response.status
  end

  it "refuses another site's post" do
    post '/ask', { 'conversation' => '', 'prompt' => 'hi' }, 'HTTP_ORIGIN' => 'https://evil.example'
    assert_equal 403, last_response.status
  end

  it 'answers a confirmation' do
    id = ask('conversation' => '', 'prompt' => 'reschedule my dentist in the calendar').body
    wait_until('a confirmation waits') { backend.load_conversation(id).activity.state == 'confirming' }
    confirmation = backend.load_conversation(id).blocks.grep(Puri::Protocol::Confirmation).find(&:pending?)
    post '/answer', { 'conversation' => id, 'confirmation' => confirmation.id, 'approved' => 'true' },
         'HTTP_ORIGIN' => 'http://example.org'
    assert_equal 204, last_response.status
    wait_until('it is answered') do
      backend.load_conversation(id).blocks.grep(Puri::Protocol::Confirmation).first.state == 'approved'
    end
  end

  it 'deletes a conversation' do
    id = backend.list_conversations.first.id
    post '/delete', { 'conversation' => id }, 'HTTP_ORIGIN' => 'http://example.org'
    assert_equal 204, last_response.status
    refute_includes backend.list_conversations.map(&:id), id
  end

  # The stream ends once the feed closes, so the spec reads it whole.
  it 'streams a conversation from the whole of it, the list of conversations first' do
    id = backend.list_conversations.first.id
    feed.close
    get "/events?conversation=#{id}"
    assert_equal 'text/event-stream', last_response.media_type
    assert_equal %w[conversations snapshot], last_response.body.scan(/^event: (\w+)$/).flatten
  end
end
