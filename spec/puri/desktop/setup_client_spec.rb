# frozen_string_literal: true

require 'gtk_helper'

RSpec.describe 'Puri::Desktop::SetupClient' do
  p = Puri::Protocol

  let(:backend) { Puri::Dummy::Setup.new(pace: 0) { |event| client.deliver(event) } }
  let(:client) { Puri::Desktop::SetupClient.new(backend) }

  after { backend.close }

  it 'implements every SetupBackend method, as does the dummy' do
    p::SetupBackend.instance_methods.each do |name|
      [Puri::Desktop::SetupClient, Puri::Dummy::Setup].each do |side|
        refute_equal p::SetupBackend, side.instance_method(name).owner, "#{side} doesn't implement #{name}"
      end
    end
  end

  it "hands the backend's events to subscribers on the main loop, until they unsubscribe" do
    seen = []
    kept = []
    listener = client.subscribe { seen << [_1, Thread.current] }
    client.subscribe { kept << _1 }
    client.check
    wait_until('the run ends') { seen.any? { |event, _| !event.running } }
    assert(seen.all? { |_, thread| thread == Thread.main })
    client.unsubscribe(listener)
    seen.clear
    kept.clear
    client.check
    wait_until('the next run ends') { kept.any? { !_1.running } }
    assert_empty seen
  end
end
