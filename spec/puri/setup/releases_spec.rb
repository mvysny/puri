# frozen_string_literal: true

require 'socket'
require_relative '../../support/fake_model_server'

# On a stand-in for GitHub, which redirects the newest release's page to its tag's.
RSpec.describe Puri::Setup::Releases do
  list = 'https://github.com/mvysny/puri/releases'

  let(:changes) { Thread::Queue.new }
  let(:now) { [0.0] }

  after do
    @releases&.close
    @github&.close
  end

  # @param location [String, nil] where GitHub redirects to
  # @param status [String]
  # @return [void]
  def github(location, status: '302 Found')
    @github = FakeModelServer.new('', status:, location:)
  end

  # @param installed [String]
  # @param latest [String]
  # @return [Puri::Setup::Releases] started
  def look(installed: '0.2', latest: "#{@github.url}/latest")
    @releases = described_class.new(installed:, latest:, tick: 0.01, clock: -> { now.first })
    @releases.on_changed { changes << _1 }
    @releases.start
    @releases
  end

  # @param count [Integer]
  # @return [void]
  def wait_for_requests(count)
    200.times { @github.requests.size >= count ? return : sleep(0.01) }
    raise "GitHub got #{@github.requests.size} requests, not #{count}"
  end

  it 'tells of a newer release once, and opens the fixed address, not what GitHub answered' do
    github("#{list}/tag/0.10")
    releases = look(installed: '0.9')
    release = changes.pop(timeout: 5)
    assert_equal Puri::Protocol::Release.new(version: '0.10', page: "#{@github.url}/latest"), release
    assert_equal release, releases.newer
    now[0] += described_class::DAY
    wait_for_requests(2)
    sleep 0.05
    assert_empty changes
  end

  it 'asks once a day, however often it looks at the clock' do
    github("#{list}/tag/0.2")
    look
    wait_for_requests(1)
    now[0] += described_class::DAY - 1
    sleep 0.1
    assert_equal ['/latest'], @github.requests
    now[0] += 1
    wait_for_requests(2)
    assert_empty changes, '0.2 itself runs'
  end

  it 'tells whoever runs the version to come, or an older one, of a release' do
    { '0.2.dev' => true, '0.1' => true, '0.2' => false, '0.2.1' => false, '0.3.dev' => false }.each do |installed, told|
      github("#{list}/tag/0.2")
      look(installed:)
      wait_for_requests(1)
      release = changes.pop(timeout: told ? 5 : 0.1)
      assert_equal told, !release.nil?, installed
      @releases.close
      @github.close
    end
    @github = nil
  end

  it 'takes no release at all for an answer' do
    github(list)
    _, err = capture_io do
      look
      wait_for_requests(1)
      sleep 0.1
    end
    assert_equal [1, ''], [@github.requests.size, err]
  end

  it 'says why it has no answer, and asks again at the next tick' do
    {
      [nil, '500 Internal Server Error'] => 'answered HTTP 500',
      ["#{list}/tag/0.3-beta", '302 Found'] => '/tag/0.3-beta names no version',
      ["#{list}/tag/0.3?x=<b>", '302 Found'] => 'names no version'
    }.each do |(location, status), why|
      github(location, status:)
      _, err = capture_io do
        look
        wait_for_requests(2)
        @releases.close
      end
      assert_match(/\Apuri: can't look for a newer release: .*#{Regexp.escape(why)}/, err)
      assert_nil @releases.newer
      @github.close
    end
    @github = nil
  end

  it 'outlives a GitHub out of reach' do
    port = TCPServer.open('127.0.0.1', 0) { _1.addr[1] }
    _, err = capture_io do
      look(latest: "http://127.0.0.1:#{port}/latest")
      sleep 0.1
      @releases.close
    end
    assert_operator err.lines.grep(/can't look for a newer release: .*refused/).size, :>, 1, err
  end

  it "has Puri's version in a form that a release can be newer than" do
    assert_match(/\A\d+\.\d+(\.\d+)?(\.dev)?\z/, Puri::VERSION)
  end
end
