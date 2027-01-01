# frozen_string_literal: true

require 'gtk_helper'
require 'dbus'
require 'tmpdir'

# On a bus of its own that can start no service, so no spec opens the developer's GNOME Maps or browser.
RSpec.describe 'Puri::Desktop::MapsLauncher' do
  # GNOME Maps as the bus sees it, telling what it was asked to open.
  maps = Class.new(DBus::Object) do
    attr_accessor :asked

    dbus_interface 'org.freedesktop.Application' do
      dbus_method :Open, 'in uris:as, in platform_data:a{sv}' do |uris, platform_data|
        asked << [uris, platform_data]
      end
    end
  end

  around do |example|
    Dir.mktmpdir('puri-maps') do |dir|
      address = "unix:path=#{dir}/bus"
      File.write("#{dir}/bus.conf", <<~XML)
        <busconfig>
          <type>session</type>
          <listen>#{address}</listen>
          <policy context="default">
            <allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/>
          </policy>
        </busconfig>
      XML
      pid = Process.spawn('dbus-daemon', '--nofork', "--config-file=#{dir}/bus.conf")
      wait_until('the bus is up') { File.socket?("#{dir}/bus") }
      @address = address
      @bus = Gio::DBusConnection.new(address, %i[authentication_client message_bus_connection], nil, nil)
      example.run
    ensure
      Process.kill('TERM', pid)
      Process.wait(pid)
    end
  end

  let(:url) { 'https://www.openstreetmap.org/node/1?q="it\'s"' }
  let(:browsed) { [] }

  it 'opens the place in GNOME Maps' do
    asked = Queue.new
    service = DBus::BusConnection.new(@address).request_service('org.gnome.Maps')
    service.export(maps.new('/org/gnome/Maps').tap { _1.asked = asked })
    loop = DBus::Main.new
    loop << service.connection
    thread = Thread.new { loop.run }

    Puri::Desktop::MapsLauncher.open(url, bus: @bus) { browsed << _1 }
    wait_until('Maps was asked') { asked.size.positive? }
    assert_equal [url], asked.pop.first
    assert_empty browsed
  ensure
    thread&.kill
  end

  it "opens the place in the browser where GNOME Maps isn't installed" do
    Puri::Desktop::MapsLauncher.open(url, bus: @bus) { browsed << _1 }
    wait_until('the browser was asked') { browsed.any? }
    assert_equal [url], browsed
  end
end
