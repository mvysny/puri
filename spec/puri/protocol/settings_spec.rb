# frozen_string_literal: true

RSpec.describe Puri::Protocol::Settings do
  p = Puri::Protocol

  let(:settings) do
    described_class.new(**described_class.members.to_h { [_1, nil] },
                        servers: [p::ServerSettings.new(id: 's1', url: 'http://a')],
                        models: [p::ModelSettings.new(server: 's1', model: 'qwen', params: '{"top_k":20}'),
                                 p::ModelSettings.new(server: 's9', model: 'ornith')])
  end

  it 'makes up an id for a new server that nothing uses, a model of a deleted server included' do
    more = settings.with_server(p::ServerSettings.new(url: 'http://b'))
    assert_equal %w[s1 s2], more.servers.map(&:id)
    freed = more.without_server('s1').with_server(p::ServerSettings.new(url: 'http://c'))
    assert_equal %w[s2 s3], freed.servers.map(&:id), 'qwen must not land on a server it never ran on'
  end

  it 'puts an edited server in its place' do
    edited = settings.with_server(settings.server('s1').with(url: 'http://z'))
    assert_equal([['s1', 'http://z']], edited.servers.map { [_1.id, _1.url] })
  end

  it 'adds, replaces, deletes and reorders models' do
    added = settings.with_model(p::ModelSettings.new(server: 's1', model: 'x'))
    assert_equal %w[qwen ornith x], added.models.map(&:model)
    assert_equal %w[x qwen ornith], added.with_default_model(2).models.map(&:model)
    assert_equal %w[qwen x], added.without_model(1).models.map(&:model)
    replaced = settings.with_model(p::ModelSettings.new(server: 's1', model: 'y'), at: 0)
    assert_equal %w[y ornith], replaced.models.map(&:model)
  end

  it "drops a model's sampling numbers only when another model is picked" do
    qwen = settings.models.first
    assert_equal '{"top_k":20}', qwen.pick(server: 's2', model: 'qwen', thinking: false).params
    assert_nil qwen.pick(server: 's1', model: 'ornith', thinking: true).params
  end
end
