# frozen_string_literal: true

require 'gtk_helper'

RSpec.describe 'Puri::Desktop::ReleaseNotice' do
  let(:page) { 'https://github.com/mvysny/puri/releases' }
  let(:backend) { Puri::Dummy::Setup.new(pace: 0, release:) { |event| client.deliver(event) } }
  let(:client) { Puri::Desktop::SetupClient.new(backend) }
  let(:notice) { Puri::Desktop::ReleaseNotice.new(client) }
  let(:release) { nil }

  after { backend.close }

  # @param version [String, nil]
  # @return [void]
  def release!(version)
    release = version && Puri::Protocol::Release.new(version:, page:)
    client.deliver(Puri::Protocol::ReleaseChanged.new(release:))
    wait_until('the main loop turns') { !GLib::MainContext.default.pending? }
  end

  it 'shows a release that comes out while Puri runs, and its page' do
    refute notice.visible?
    release!('0.2')
    assert notice.visible?
    assert_equal ['Puri 0.2 is out', page], [notice.text, notice.page_button.uri]
    release!(nil)
    refute notice.visible?
  end

  it 'stays away once dismissed, until a still newer one' do
    notice
    release!('0.2')
    notice.dismiss_button.signal_emit('clicked')
    refute notice.visible?
    release!('0.2')
    refute notice.visible?
    release!('0.3')
    assert notice.visible?
  end

  context 'with one out already' do
    let(:release) { '0.2' }

    it 'shows it at once' do
      assert notice.visible?
      assert_equal 'Puri 0.2 is out', notice.text
    end
  end

  it 'is in the popup, where the pill shows it too' do
    core = Puri::Dummy::Backend.new(think: 0, pace: 0, title_delay: 0) { |event| core_client.deliver(event) }
    core_client = Puri::Desktop::BackendClient.new(core)
    window = Puri::Desktop::PopupWindow.new(GTK_APP, core_client, client)
    window.present
    release!('0.2')
    refute window.expanded?
    assert window.release_notice.mapped?
  ensure
    window&.destroy
    core&.close
  end
end
