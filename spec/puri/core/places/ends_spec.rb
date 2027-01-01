# frozen_string_literal: true

require 'json'

RSpec.describe Puri::Core::Places::Ends do
  pl = Puri::Core::Places

  let(:fake) { FakeOsm.new }
  let(:notebook) { pl::Notebook.new(tiles: nil) }

  # Photon's likeliest for "Peltolantie 2, Vantaa" on 2027-01-01: no house, a business in it.
  before do
    grill = { name: "FuFu's Grilli", osm_value: 'fast_food', osm_type: 'N', osm_id: 13_274_634_431,
              street: 'Peltolantie', housenumber: '2', postcode: '01300', city: 'Vantaa' }
    found = { geometry: { coordinates: [25.0318288, 60.2933115] }, properties: grill }
    fake.answer('/api/', body: JSON.generate(features: [found]))
  end

  after { fake.close }

  # @param text [String]
  # @return [Puri::Core::Places::Place]
  def place(text) = described_class.place(text, osm: fake.places, notebook:)

  it 'keeps an address an address, not the business found there' do
    ['Peltolantie 2, Vantaa', 'peltolantie 2', '2 Peltolantie, 01300 Vantaa'].each do |text|
      assert_equal 'Peltolantie 2, 01300 Vantaa', place(text).label, text
    end
    assert_equal 'https://www.openstreetmap.org/?mlat=60.293312&mlon=25.031829&zoom=17', place('Peltolantie 2').url
  end

  it 'keeps the business when its name was asked for, with its address or a name of another spelling' do
    ["FuFu's Grilli, Peltolantie 2, Vantaa", 'Fufu grill Vantaa', 'Peltolantie 21, Vantaa'].each do |text|
      assert_equal "FuFu's Grilli", place(text).name, text
    end
  end

  it 'numbers a place only when asked to' do
    place('Peltolantie 2')
    assert_empty notebook
    assert_equal 1, described_class.resolve('Peltolantie 2', osm: fake.places, notebook:).first
  end
end
