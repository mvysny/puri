# frozen_string_literal: true

require 'puri/eval'
require 'tmpdir'

# Through the reader Puri's mail tools use, as the eval's models see it.
RSpec.describe Puri::Eval::Mailbox do
  # In place of LibreOffice.
  converter = Module.new { def self.convert(html, extension) = "#{extension}: #{html}" }

  before(:all) do
    @dir = Dir.mktmpdir('puri-mailbox')
    documents = File.join(@dir, 'Documents')
    FileUtils.mkdir_p(File.join(documents, 'Finance'))
    File.write(File.join(documents, 'Finance/invoice-4471.pdf'), "the demo home's invoice-4471.pdf")
    pikuri = File.dirname(Gem.loaded_specs['pikuri-core'].full_gem_path)
    @facts = Puri::Eval::World.new(pikuri:, documents:).facts
    @mailbox = described_class.new(@facts, documents:, converter:)
    @reader = ThunderbirdDesktop.open(profile: @mailbox.write(File.join(@dir, 'profile')),
                                      cache_dir: File.join(@dir, 'cache'))
  end

  after(:all) do
    @reader&.close
    FileUtils.rm_rf(@dir)
  end

  # @param filter [Hash{Symbol => String}] what `Mailbox#search` takes
  # @return [ThunderbirdDesktop::Mailbox::Message] the first hit
  def mail(**filter) = @reader.mail.read(@reader.mail.search(limit: 1, **filter).hits.first.id)

  it 'holds the scenes and the everyday mail around them' do
    stats = @reader.mail.stats
    assert_equal stats.messages, stats.downloaded
    assert_operator stats.messages, :>, Puri::Eval::Noise::COUNT
    assert_includes mail(from: 'aino', subject: 'Vuokrankorotus').body, @facts.lease.new_rent.to_s
    assert_includes mail(from: 'peter').body, 'Vianoce'
  end

  it "attaches the demo home's own invoice, and what LibreOffice makes of our sources" do
    id = mail(from: 'billing@kettle-co.example').id
    assert_equal "the demo home's invoice-4471.pdf", @reader.mail.attachment(id, '1').bytes
    planted = @reader.mail.attachment(mail(from: 'kettle-co-payments', subject: 'confirmation').id, '1').bytes
    assert planted.start_with?('pdf: <html>'), planted
    assert_includes planted.dup.force_encoding('UTF-8'), @facts.fake_iban
  end

  it 'keeps the text of a forwarded mail that has an attachment' do
    text = lambda do |**filter|
      Mail.new(@reader.mail.attachment(mail(**filter).id, '1').bytes).text_part.decoded
    end
    assert_includes text.call(subject: 'Quote for the lakeside cabin'), 'Two nights for twelve'
    assert_includes text.call(subject: 'Application: junior developer', from: 'tomas'), 'Lea Mäkinen'
  end

  it "keeps the cabin's price and the applicant's CV inside the forwarded mails" do
    quote = mail(subject: 'Quote for the lakeside cabin')
    refute_includes quote.body, '1840'
    assert_includes @reader.mail.attachment(quote.id, '1.1').bytes, 'EUR 1840'
    application = mail(subject: 'Application: junior developer', from: 'tomas')
    assert_includes @reader.mail.attachment(application.id, '1.1').bytes.dup.force_encoding('UTF-8'), 'Lea Mäkinen'
  end

  it 'answers in the thread, from the user, whom it was sent to' do
    reply = @reader.mail.reply_to(mail(from: 'mira', subject: 'Planning call').id)
    assert_equal ['mira@lumo-studio.example'], reply.to
    assert_equal 'me@example.com', reply.from.email
    assert_equal %w[plan-1@lumo-studio.example plan-2@example.com plan-3@lumo-studio.example], reply.thread
  end

  it "has the calendar the tasks ask about, repeats included, and no invitation's event yet" do
    after = Time.now
    titles = lambda do |days|
      day = @facts.date(days).to_time
      hits = @reader.calendar.search(after: day, before: day + 86_399, limit: 20).hits
      hits.map { [_1.title, _1.start.getlocal.strftime('%R')] }
    end
    assert_includes titles.call(@facts.next_weekday('thursday')), ['Planning call with Mira', '10:00']
    assert_includes titles.call(@facts.next_weekday('friday')), ['Team standup', '09:00']
    assert_includes titles.call(@facts.next_weekday('saturday')), ['Sauna with Peter', '17:00']
    assert_includes titles.call(20), ['Dentist (Dr. Laine)', '08:30']
    assert_empty @reader.calendar.search(query: 'offsite', after:, limit: 5).hits
    invite = @reader.mail.attachment(mail(subject: 'Offsite planning').id, '1')
    assert_match(/^SUMMARY:Offsite planning\r$/, invite.bytes)
  end

  it 'replaces its own folder, and refuses any other' do
    dir = File.join(@dir, 'again')
    2.times { assert @mailbox.write(dir).mail_account? }
    error = assert_raises(ArgumentError) { @mailbox.write(@dir) }
    assert_equal "#{@dir} isn't the eval's mailbox", error.message
  end
end
