# frozen_string_literal: true

require 'gtk_helper'

RSpec.describe 'Puri::Desktop::SettingsWindow' do
  p = Puri::Protocol

  let(:backend) { Puri::Dummy::Setup.new(pace: 0) { |event| client.deliver(event) } }
  let(:client) { Puri::Desktop::SetupClient.new(backend) }
  let(:window) { Puri::Desktop::SettingsWindow.new(GTK_APP, client) }
  let(:restarts) { [] }

  before do
    restart = Gio::SimpleAction.new('restart')
    restart.signal_connect('activate') { restarts << true }
    GTK_APP.add_action(restart)
    window.present
  end

  after do
    window.destroy
    GTK_APP.remove_action('restart')
    backend.close
  end

  # @param member [Symbol] of the settings
  # @return [Gtk::Widget] its row
  def row(member)
    window.features.lazy.filter_map { |group| group.row(member) }.first or raise "no row for #{member}"
  end

  # @return [Puri::Desktop::EditDialog] the one open
  def dialog = window.visible_dialog

  # @param group [Puri::Desktop::ConnectionsGroup]
  # @param at [Integer]
  # @param tooltip [String]
  # @return [Gtk::Button] of a row
  def button(group, at, tooltip)
    find(group.rows[at]) { _1.is_a?(Gtk::Button) && _1.tooltip_text == tooltip }
  end

  # @param widget [Gtk::Widget]
  # @yieldparam widget [Gtk::Widget]
  # @yieldreturn [Boolean]
  # @return [Gtk::Widget, nil] the first the block likes, depth first
  def find(widget, &)
    return widget if yield(widget)

    child = widget.first_child
    while child
      found = find(child, &) and return found
      child = child.next_sibling
    end
  end

  it 'has nothing to apply until something changes, and again once it is changed back' do
    refute window.apply_button.sensitive?
    row(:mail).active = false
    assert window.changed?
    assert window.apply_button.sensitive?
    row(:mail).active = true
    refute window.apply_button.sensitive?
  end

  it 'saves what the rows say, and restarts' do
    row(:places).active = false
    row(:brave_key).text = 'B'
    row(:dictation).active = true
    row(:release_check).active = false
    window.apply
    assert_equal [true], restarts
    refute backend.saved.release_check
    assert_equal [false, 'B', true, 'http://127.0.0.1:8081'],
                 [backend.saved.places, backend.saved.brave_key, backend.saved.dictation, backend.saved.dictation_url]
  end

  it 'shows what is wrong, and neither saves nor restarts' do
    before = backend.saved
    button(window.models, 0, 'Delete').signal_emit('clicked')
    assert_empty window.models.rows
    window.apply
    assert_empty restarts
    assert_equal before, backend.saved
    assert_equal 'Puri needs a model to answer with: add one under Models.', dialog.body
  end

  it 'shows only the rows that count for what is switched on' do
    assert row(:weather).visible?
    row(:places).active = false
    refute row(:weather).visible?
    refute row(:tiles).visible?

    refute row(:dictation_url).visible?
    row(:dictation).active = true
    assert row(:dictation_url).visible?
    assert_equal 'http://127.0.0.1:8081', row(:dictation_url).text
  end

  it 'shows each check beside its setting, while the setting is the one checked' do
    checks = -> { find(window.features.first) { _1.is_a?(Puri::Desktop::ChecksRow) } }
    server = -> { window.servers.rows.first.subtitle }
    wait_until('the checks are in') { checks.call.visible? }
    assert_equal(['mail'], checks.call.lines.map { _1.check.id })
    assert_equal 'The model, Qwen3.5-4B, on http://127.0.0.1:8080', server.call

    row(:mail).active = false
    refute checks.call.visible?
    window.servers.rows.first.signal_emit('activated')
    dialog.address.text = 'http://box:8080'
    dialog.save_button.signal_emit('clicked')
    assert_equal '', server.call
  end

  it "leaves the servers' rows alone while a check is being fixed" do
    line = -> { window.features.lazy.filter_map { |group| find(group) { _1.is_a?(Puri::Desktop::CheckLine) && _1.check.id == 'documents' } }.first }
    wait_until('the checks are in') { line.call && window.servers.rows.first.subtitle != '' }
    rows = window.servers.rows
    client.fix('documents')
    wait_until('it is fixed') { line.call.check.state == 'note' }
    assert_same rows, window.servers.rows
  end

  it 'applies a file with a mistake unchanged, as reading it may have mended it' do
    broken = p::ChecksChanged.new(running: false, checks: [
                                    p::Check.new(id: 'config', about: 'config', state: 'todo', text: 'no model')
                                  ])
    to = client
    backend.define_singleton_method(:publish) { |**| to.deliver(broken) }
    client.check
    wait_until('it can be applied') { window.apply_button.sensitive? }
    refute window.changed?
    window.apply
    assert_equal [true], restarts
  end

  describe 'the server dialog' do
    it 'tests a server, says what it found, and adds it whatever that was' do
      window.servers.add_button.signal_emit('clicked')
      open = dialog
      refute open.save_button.sensitive?
      open.address.text = 'http://off:8080'
      open.test_button.signal_emit('activated')
      wait_until('it answers') { open.result.text.start_with?('It has') }
      assert_equal 'It has no answer for Puri: connection refused.', open.result.text
      open.address.text = 'http://box:8080'
      assert_equal '', open.result.text, 'that was another address'
      open.test_button.signal_emit('activated')
      wait_until('it answers') { open.result.text.start_with?('It answers') }
      assert_equal 'It answers, and has Ornith-1.5, Qwen3.5-4B.', open.result.text
      open.save_button.signal_emit('clicked')
      assert_equal %w[http://127.0.0.1:8080 http://box:8080], window.servers.rows.map(&:title)
      assert_equal %w[s1 s2], window.settings.servers.map(&:id)
    end
  end

  describe 'the model dialog' do
    it 'adds one of the models the server lists' do
      window.models.add_button.signal_emit('clicked')
      open = dialog
      refute open.save_button.sensitive?
      wait_until('the server lists its models') { open.save_button.sensitive? }
      assert_equal ['http://127.0.0.1:8080', 'Ornith-1.5'], [open.server_row.subtitle, open.model_row.subtitle]
      open.model_row.selected = 1
      open.thinking_row.active = false
      open.save_button.signal_emit('clicked')
      assert_equal p::ModelSettings.new(server: 's1', model: 'Qwen3.5-4B', thinking: false),
                   window.settings.models.last

      button(window.models, 1, 'Make it the default').signal_emit('clicked')
      assert_equal 'Qwen3.5-4B', window.models.rows.first.title
      assert_equal 'The default · http://127.0.0.1:8080', window.models.rows.first.subtitle
    end

    it "keeps an edited model, its params too, while its server doesn't answer" do
      window.servers.rows.first.signal_emit('activated')
      dialog.address.text = 'http://off:8080'
      dialog.save_button.signal_emit('clicked')
      before = window.settings.models.first
      wait_until('the server dialog is gone') { dialog.nil? }

      window.models.rows.first.signal_emit('activated')
      open = dialog
      wait_until('the server fails') { open.result.text.include?('connection refused') }
      open.thinking_row.active = false
      open.save_button.signal_emit('clicked')
      assert_equal before.with(thinking: false), window.settings.models.first
      refute_nil before.params
    end
  end

  it 'asks before it closes over changes, and forgets them when told to' do
    row(:mail).active = false
    window.close
    assert window.visible?
    find(dialog) { _1.is_a?(Gtk::Button) && _1.label == 'Discard' }.signal_emit('clicked')
    wait_until('it closes') { !window.visible? }
    window.present
    assert row(:mail).active?
    window.close
    refute window.visible?, 'nothing to ask about'
  end

  it 'says so in place of the rows when the file is no settings' do
    window.close
    backend.define_singleton_method(:load_settings) { nil }
    window.present
    assert_nil window.settings
    refute window.apply_button.sensitive?
    client.deliver(p::ChecksChanged.new(running: false, checks: [
                                          p::Check.new(id: 'config', about: 'config', state: 'todo', text: 'line 3')
                                        ]))
    page = find(window.content) { _1.is_a?(Adw::StatusPage) }
    wait_until('it says why') { page.description == 'line 3' }
    refute window.apply_button.sensitive?, 'there are no settings to apply'
  end

  context 'with an answer running' do
    let(:core) { Puri::Dummy::Backend.new(think: 5, pace: 0, title_delay: 5) { |event| core_client.deliver(event) } }
    let(:core_client) { Puri::Desktop::BackendClient.new(core) }
    let(:window) { Puri::Desktop::SettingsWindow.new(GTK_APP, client, core_client) }

    after { core.close }

    it 'says on the button that a restart cuts it off' do
      assert_equal 'Apply and restart', window.apply_button.label
      id = core_client.ask(nil, 'hi')
      wait_until('the button says so') { window.apply_button.label == 'Cut off the answer and restart' }
      core_client.cancel(id)
      wait_until('it is over') { window.apply_button.label == 'Apply and restart' }
    end
  end
end
