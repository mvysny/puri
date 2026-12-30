# frozen_string_literal: true

require 'mail'
require 'tmpdir'

RSpec.describe Puri::Core::Outbox do
  drafts = Pikuri::Thunderbird::Handoff
  offer = Puri::Core::Handoff::OFFER

  around do |example|
    Dir.mktmpdir('puri-outbox') do |dir|
      @profile_dir = File.join(dir, 'a profile')
      Dir.mkdir(@profile_dir)
      cache = ENV.fetch('XDG_CACHE_HOME', nil)
      ENV['XDG_CACHE_HOME'] = @cache = File.join(dir, 'cache')
      @snap = File.join(dir, 'snap')
      example.run
    ensure
      ENV['XDG_CACHE_HOME'] = cache
    end
  end

  let(:thunderbird) { Puri::Core::Config::ThunderbirdTable.new(profile_dir: @profile_dir) }
  let(:reply) do
    me = ThunderbirdDesktop::Accounts::Identity.new(email: 'me@example.com', name: 'Me')
    offer.mail(drafts::Mail.new(from: me, to: ['mira@lumo.example'], cc: ['ilse@example.com', 'jo@example.com'],
                                subject: 'Re: Pläne', body: "Thursday works.\n\n> Thursday?",
                                thread: ['plan-1@lumo.example', 'plan-3@lumo.example']))['handoff']
  end

  # @param uri [String] a `file:` URI
  # @return [String]
  def path(uri) = URI.decode_uri_component(uri.delete_prefix('file://'))

  it "opens a new mail's mailto: as it is" do
    uri = 'mailto:jana@example.com?bcc=me@example.com&subject=Hi'
    assert_equal uri, described_class.new(thunderbird, sandboxed: false).stage(uri)
  end

  it 'writes a reply as a draft where Thunderbird can read it, from the address it reached, threaded' do
    uri = described_class.new(thunderbird, sandboxed: false).stage(reply)
    assert path(uri).start_with?(File.join(@profile_dir, 'pikuri-outbox/')), uri
    assert_includes uri, '/a%20profile/'
    assert_equal 'reply.eml', File.basename(uri)
    mail = Mail.read(path(uri))
    assert_equal 'me@example.com', mail[:from].decoded
    assert_equal [['mira@lumo.example'], ['ilse@example.com', 'jo@example.com']], [mail.to, mail.cc]
    assert_equal 'Re: Pläne', mail.subject
    assert_equal ['plan-3@lumo.example', ['plan-1@lumo.example', 'plan-3@lumo.example']],
                 [mail.in_reply_to, mail.references]
    assert_equal '1', mail['X-Unsent'].decoded
    assert_equal "Thursday works.\n\n> Thursday?", mail.body.decoded.force_encoding('UTF-8').gsub("\r\n", "\n")
  end

  it "keeps a Flatpak's files in Puri's own cache, the profile being read-only there" do
    outbox = described_class.new(thunderbird, sandboxed: true)
    uri = outbox.stage('puri:event?title=Dentist&start=2026-07-20T14%3A00%3A00Z')
    assert path(uri).start_with?(File.realpath(@cache)), uri
    assert_equal 'event.ics', File.basename(uri)
    assert_includes File.read(path(uri)), 'SUMMARY:Dentist'
    refute Dir.exist?(File.join(@profile_dir, 'pikuri-outbox'))
  end

  it "still opens a saved reply once mail is switched off, from Puri's cache" do
    uri = described_class.new(nil, sandboxed: false, snap: @snap).stage(reply)
    assert_equal 'reply.eml', File.basename(uri)
    assert path(uri).start_with?(File.realpath(@cache)), uri
  end

  it "puts it in the snap Thunderbird's folder when there is one, as the snap can't read the cache" do
    Dir.mkdir(@snap)
    uri = described_class.new(nil, sandboxed: false, snap: @snap).stage(reply)
    assert path(uri).start_with?(File.join(@snap, 'pikuri-outbox/')), uri
    assert_equal 'reply.eml', File.basename(uri)
    assert_includes File.read(path(uri)), 'mira@lumo.example'
  end

  it "still opens a draft when Thunderbird's profile is gone" do
    gone = Puri::Core::Config::ThunderbirdTable.new(profile_dir: File.join(@profile_dir, 'moved'))
    uri = described_class.new(gone, sandboxed: false, snap: @snap).stage(reply)
    assert_includes File.read(path(uri)), 'mira@lumo.example'
  end

  it 'refuses a saved reply to what is no address, with the error the button shows' do
    odd = 'mailto:a%20b?subject=Hi&In-Reply-To=%3Cplan-3@lumo.example%3E&References=%3Cplan-3@lumo.example%3E'
    error = assert_raises(ArgumentError) { described_class.new(nil, sandboxed: false, snap: @snap).stage(odd) }
    assert_match(/"a b" is not a single email address/, error.message)
  end

  it 'refuses a URI outside the vocabulary' do
    ['https://evil.example/', 'file:///etc/passwd', 'mailto:a@x.com?attach=%2Fetc%2Fpasswd'].each do |uri|
      assert_raises(ArgumentError, uri) { described_class.new(nil, sandboxed: false).stage(uri) }
    end
  end
end
