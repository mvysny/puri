# frozen_string_literal: true

require 'puri/eval'
require 'tmpdir'

RSpec.describe Puri::Eval::World do
  around do |example|
    Dir.mktmpdir('puri-world') do |dir|
      # Pikuri's checkout, of which the world loads the facts alone.
      facts = File.join(dir, 'pikuri/dev/demo-home/builder/facts.rb')
      FileUtils.mkdir_p(File.dirname(facts))
      File.write(facts, 'module Pikuri; module Demo; Facts ||= Data.define(:today); end; end')
      @dir = dir
      @documents, @profile = %w[Documents profile].map { File.join(dir, _1).tap { |path| Dir.mkdir(path) } }
      example.run
    end
  end

  let(:world) { described_class.new(pikuri: File.join(@dir, 'pikuri'), documents: @documents, profile_dir: @profile) }

  # @param dir [String]
  # @param at [Time]
  # @return [void]
  def mark(dir, at: Time.now)
    marker = File.join(dir, '.pikuri-demo')
    File.write(marker, '')
    File.utime(at, at, marker)
  end

  it 'takes documents and a Thunderbird profile both built today' do
    [@documents, @profile].each { mark(_1) }
    assert_nil world.guard!
  end

  it "refuses a Thunderbird profile that isn't the demo's, whose mail would reach the models" do
    mark(@documents)
    error = assert_raises(described_class::Error) { world.guard! }
    assert_equal "#{@profile} isn't pikuri's demo Thunderbird profile", error.message
  end

  it 'refuses a profile, or documents, from another day' do
    yesterday = Time.now - 86_400
    [@documents, @profile].each do |stale|
      [@documents, @profile].each { mark(_1) }
      mark(stale, at: yesterday)
      error = assert_raises(described_class::Error) { world.guard! }
      assert error.message.start_with?("#{stale} was built on #{yesterday.to_date}"), error.message
    end
  end
end
