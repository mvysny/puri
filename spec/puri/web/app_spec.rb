# frozen_string_literal: true

require 'rack/test'

RSpec.describe Puri::Web::App do
  include Rack::Test::Methods

  let(:feed) { Puri::Web::Feed.new(base: '/puri', heartbeat: nil) }
  let(:backend) { Puri::Dummy::Backend.new(think: 0, pace: 0, title_delay: 0, seed: true) { |event| feed.deliver(event) } }
  let(:app) { Puri::Web::Mount.new(described_class.new(backend:, feed:), '/puri') }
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
  def ask(fields) = post('/puri/ask', fields, 'HTTP_ORIGIN' => 'http://example.org')

  it 'serves a new conversation, the list of earlier ones beside it, its own files only' do
    get '/puri/'
    assert_equal 200, last_response.status
    assert_includes last_response.body, '<html lang="en" data-conversation="" data-base="/puri">'
    assert_includes last_response.body, 'class="conversation'
    assert_includes last_response.body, '<span id="status-model">Dummy</span>'
    assert_equal described_class::CONTENT_SECURITY_POLICY, last_response.headers['content-security-policy']
    assert_includes last_response.headers['content-security-policy'], "default-src 'self'"
    assert_equal 'no-referrer', last_response.headers['referrer-policy']
  end

  it 'serves its script, styles and manifest under its path, every link on the page starting with it' do
    get '/puri/js/app.js'
    assert_equal 200, last_response.status
    get '/puri/manifest.webmanifest'
    assert_equal 'application/manifest+json', last_response.media_type

    get '/puri'
    links = last_response.body.scan(/(?:href|src)="([^"]*)"/).flatten
    assert_includes links, '/puri/style.css'
    assert_empty(links.reject { _1.start_with?('/puri/') })
  end

  it 'starts a conversation from the first question, and renders it whole' do
    ask('conversation' => '', 'prompt' => 'how do I keep an avocado?')
    assert_equal 200, last_response.status
    id = last_response.body
    wait_until('the turn ends') { !backend.load_conversation(id).activity.running? }

    get "/puri/c/#{id}"
    assert_includes last_response.body, %(data-conversation="#{id}")
    assert_includes last_response.body, '<p class="text">how do I keep an avocado?</p>'
    assert_includes last_response.body, 'class="block reply"'
  end

  it 'answers 404 for a conversation it does not hold' do
    get '/puri/c/nope'
    assert_equal 404, last_response.status
    post '/puri/cancel', { 'conversation' => 'nope' }, 'HTTP_ORIGIN' => 'http://example.org'
    assert_equal 404, last_response.status
    get '/puri/events?conversation=nope'
    assert_equal 404, last_response.status
  end

  it 'refuses a blank question' do
    ask('conversation' => '', 'prompt' => '  ')
    assert_equal 422, last_response.status
  end

  it "refuses another site's post" do
    post '/puri/ask', { 'conversation' => '', 'prompt' => 'hi' }, 'HTTP_ORIGIN' => 'https://evil.example'
    assert_equal 403, last_response.status
  end

  it 'answers a confirmation' do
    id = ask('conversation' => '', 'prompt' => 'reschedule my dentist in the calendar').body
    wait_until('a confirmation waits') { backend.load_conversation(id).activity.state == 'confirming' }
    confirmation = backend.load_conversation(id).blocks.grep(Puri::Protocol::Confirmation).find(&:pending?)
    post '/puri/answer', { 'conversation' => id, 'confirmation' => confirmation.id, 'approved' => 'true' },
         'HTTP_ORIGIN' => 'http://example.org'
    assert_equal 204, last_response.status
    wait_until('it is answered') do
      backend.load_conversation(id).blocks.grep(Puri::Protocol::Confirmation).first.state == 'approved'
    end
  end

  it 'deletes a conversation' do
    id = backend.list_conversations.first.id
    post '/puri/delete', { 'conversation' => id }, 'HTTP_ORIGIN' => 'http://example.org'
    assert_equal 204, last_response.status
    refute_includes backend.list_conversations.map(&:id), id
  end

  context 'serving a head away from the box' do
    let(:backend) do
      Puri::Dummy::Backend.new(think: 0, pace: 0, title_delay: 0, offers: true) { |event| feed.deliver(event) }
    end

    it "draws each draft as a link the phone opens, an event's to its .ics, served as a calendar" do
      id = ask('conversation' => '', 'prompt' => 'draft them').body
      wait_until('the turn ends') { !backend.load_conversation(id).activity.running? }
      get "/puri/c/#{id}"
      links = last_response.body.scan(/<a class="handoff" href="([^"]*)">/).flatten.map { CGI.unescapeHTML(_1) }
      assert_equal 3, links.size
      assert links[0].start_with?('mailto:jana@example.com?subject=Thursday%20call&body=Hi%20Jana')
      assert_includes links[1], '&In-Reply-To=%3Cplan-3@lumo.example%3E'

      get links[2]
      assert_equal 200, last_response.status
      assert_equal 'text/calendar', last_response.media_type
      assert_match(/^SUMMARY:Dentist\r$/, last_response.body)
      get '/puri/event.ics?uri=mailto%3Aa%40x.com'
      assert_equal 404, last_response.status
    end
  end

  # The stream ends once the feed closes, so the spec reads it whole.
  it 'streams a conversation from the whole of it, the list of conversations first' do
    id = backend.list_conversations.first.id
    feed.close
    get "/puri/events?conversation=#{id}"
    assert_equal 'text/event-stream', last_response.media_type
    assert_equal %w[conversations snapshot], last_response.body.scan(/^event: (\w+)$/).flatten
  end
end
