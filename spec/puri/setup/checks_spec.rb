# frozen_string_literal: true

require 'json'
require 'tmpdir'

# The checks on real programs and servers are `spec/setup_spec.rb`'s.
RSpec.describe Puri::Setup::Checks do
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
      raw = JSON.parse(File.read(Puri::Core::Config::EXAMPLE)).merge('documents' => { 'folder' => folder })
      check = described_class.new(Puri::Core::Config.from_h(raw)).send(:indexed, index, folder)
      assert_equal "Puri can't read #{folder} in GNOME's file index: Access to graph is disallowed 'DEFAULT'",
                   check.text
      assert_nil check.fix
    end
  end
end
