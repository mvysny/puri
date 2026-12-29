# frozen_string_literal: true

require 'json'
require 'tmpdir'

# The checks on real programs and servers are `spec/setup_spec.rb`'s.
RSpec.describe Puri::Setup::Checks do
  # @param folder [String] the documents'
  # @param sandboxed [Boolean]
  # @return [Puri::Setup::Checks]
  def checks(folder, sandboxed:)
    raw = JSON.parse(File.read(Puri::Core::Config::EXAMPLE)).merge('documents' => { 'folder' => folder })
    described_class.new(Puri::Core::Config.from_h(raw), sandboxed:)
  end

  it "says so when GNOME's file index refuses to be read, rather than offer to index anew" do
    refusing = Module.new do
      define_singleton_method(:unavailable_reason) { |**| nil }
      define_singleton_method(:read_text) do |_path|
        raise Pikuri::Fileindex::LocalSearch::CommandError, "Access to graph is disallowed 'DEFAULT'"
      end
    end
    Dir.mktmpdir('puri-checks') do |folder|
      File.write(File.join(folder, 'lease.docx'), 'a lease')
      index = Puri::Setup::FileIndex.new(backend: refusing, command: ['sh', '-c', 'echo Indexer is idle'])
      check = checks(folder, sandboxed: false).send(:indexed, index, folder)
      assert_equal "Puri can't read #{folder} in GNOME's file index: Access to graph is disallowed 'DEFAULT'",
                   check.text
      assert_nil check.fix
    end
  end

  it 'asks only the index in a Flatpak, which has neither its settings nor its command' do
    reason = nil
    backend = Module.new { define_singleton_method(:unavailable_reason) { |**| reason } }
    index = Puri::Setup::FileIndex.new(backend:, command: ['/nonexistent/localsearch'])
    Dir.mktmpdir('puri-checks') do |folder|
      check = -> { checks(folder, sandboxed: true).send(:indexed, index, folder) }
      assert_equal ['done', "Your documents, #{folder}, in GNOME's file index"], [check.call.state, check.call.text]
      reason = 'nothing there is indexed. Add it under GNOME Settings → Search.'
      assert_equal ['todo', "Puri can't search #{folder} yet: #{reason}"], [check.call.state, check.call.text]
      assert_nil check.call.fix
    end
  end
end
