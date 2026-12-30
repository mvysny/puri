# frozen_string_literal: true

require 'puri/eval'
require 'tmpdir'

RSpec.describe Puri::Eval::World do
  around do |example|
    Dir.mktmpdir('puri-world') do |dir|
      @documents = File.join(dir, 'Documents').tap { Dir.mkdir(_1) }
      example.run
    end
  end

  # Bundler's checkout of pikuri is the whole repo, the demo home included.
  let(:pikuri) { File.dirname(Gem.loaded_specs['pikuri-core'].full_gem_path) }
  let(:world) { described_class.new(pikuri:, documents: @documents) }

  # @param at [Time]
  # @return [void]
  def mark(at: Time.now)
    marker = File.join(@documents, '.pikuri-demo')
    File.write(marker, '')
    File.utime(at, at, marker)
  end

  it 'takes documents built today' do
    mark
    assert_nil world.guard!
  end

  it "refuses documents that aren't the demo's, which would reach the models" do
    error = assert_raises(described_class::Error) { world.guard! }
    assert_equal "#{@documents} isn't pikuri's demo home", error.message
  end

  it 'refuses documents from another day' do
    yesterday = Time.now - 86_400
    mark(at: yesterday)
    error = assert_raises(described_class::Error) { world.guard! }
    assert error.message.start_with?("#{@documents} was built on #{yesterday.to_date}"), error.message
  end

  it "loads every task over the facts, pikuri's and our own" do
    tasks = Puri::Eval::Task.load(world.facts).to_h { [_1.id, _1.expect] }
    assert_equal 35, tasks.size
    assert_equal 'mira@lumo-studio.example', tasks['reply-mira']['draft']['to']
    assert_equal ['@num:4000'], tasks['card-limit']['answer_has']
    assert_equal ['@num:1840'], tasks['cabin-budget']['answer_has'].take(1)
  end
end
