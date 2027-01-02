# frozen_string_literal: true

require 'dbus'
require 'fileutils'
require 'tmpdir'

# The desktop's portals for shortcuts and the background, and a Puri that counts its activations, on a
# session bus of its own. They answer as GNOME 51's do (`R_portal_shortcut`):
#
#   portal = FakePortal.start                # nil where dbus-daemon is missing
#   portal.shortcuts = [['open', '<Alt><Super>space']]   # what the user picks; [] for no keys, nil for Cancel
#   portal.at_login = false                  # background refused
#   portal.press('t0k3n')
#   portal.activations                       # => ["t0k3n"]
#   portal.calls                             # => [["BindShortcuts", "LOGO+ALT+space"], …]
#   portal.stop
class FakePortal
  # `org.freedesktop.portal.Desktop`'s object.
  class Desktop < DBus::Object
    # @param owner [FakePortal]
    def initialize(owner)
      super('/org/freedesktop/portal/desktop')
      @owner = owner
    end

    # Remembers who calls, whose name is in the path its answer comes from.
    #
    # @param msg [DBus::Message]
    # @return [void]
    def dispatch(msg)
      @sender = msg.sender.delete(':').tr('.', '_')
      super
    end

    dbus_interface 'org.freedesktop.portal.GlobalShortcuts' do
      dbus_method :CreateSession, 'in options:a{sv}, out handle:o' do |options|
        session = "#{path}/session/#{@sender}/#{options['session_handle_token']}"
        [respond(options, 0, 'session_handle' => ['s', session])]
      end

      dbus_method :BindShortcuts, 'in session:o, in shortcuts:a(sa{sv}), in parent:s, in options:a{sv}, ' \
                                  'out handle:o' do |session, shortcuts, _, options|
        @owner.session = session
        @owner.calls << ['BindShortcuts', shortcuts.first.last['preferred_trigger']]
        bound = @owner.bound
        [respond(options, bound ? 0 : 2, bound ? { 'shortcuts' => ['a(sa{sv})', bound] } : {})]
      end
    end

    dbus_interface 'org.freedesktop.portal.Background' do
      dbus_method :RequestBackground, 'in parent:s, in options:a{sv}, out handle:o' do |_, options|
        @owner.calls << ['RequestBackground', options['commandline']]
        granted = @owner.at_login
        [respond(options, granted ? 0 : 1, 'background' => ['b', granted], 'autostart' => ['b', granted])]
      end
    end

    private

    # @param options [Hash{String => Object}] the call's
    # @param code [Integer]
    # @param results [Hash{String => Array(String, Object)}]
    # @return [String] the request's path
    def respond(options, code, results)
      handle = "#{path}/request/#{@sender}/#{options['handle_token']}"
      @owner.emit(handle, 'org.freedesktop.portal.Request', 'Response', ['u', code], ['a{sv}', results])
      handle
    end
  end

  # The running Puri's own object.
  class App < DBus::Object
    # @param owner [FakePortal]
    def initialize(owner)
      super('/io/github/mvysny/Puri')
      @owner = owner
    end

    dbus_interface 'org.freedesktop.Application' do
      dbus_method :Activate, 'in platform_data:a{sv}' do |platform_data|
        @owner.activations << platform_data['activation-token']
        []
      end
    end
  end

  # @return [String]
  SHORTCUTS = 'org.freedesktop.portal.GlobalShortcuts'

  # @return [String] the private bus's address
  attr_reader :address

  # @return [Array<Array(String, Object)>] each method that decides something, with what it was asked
  attr_reader :calls

  # @return [Thread::Queue] the token of each activation
  attr_reader :activations

  # @return [Array<Array(String, String)>, nil] the next answer: shortcut ids with their keys; nil for Cancel
  attr_accessor :shortcuts

  # @return [Boolean]
  attr_accessor :at_login

  # @return [String] the latest session's path
  attr_accessor :session

  # @param portals [Boolean] false for a desktop with none
  # @return [FakePortal, nil] nil, so the specs skip, where dbus-daemon is missing
  def self.start(portals: true)
    return nil unless ENV.fetch('PATH', '').split(File::PATH_SEPARATOR).any? { File.executable?("#{_1}/dbus-daemon") }

    new.tap { |portal| portal.boot(portals:) }
  end

  def initialize
    @dir = Dir.mktmpdir('puri-portal')
    @address = "unix:path=#{@dir}/bus"
    @calls = []
    @activations = Thread::Queue.new
    @shortcuts = [['open', '<Alt><Super>space']]
    @at_login = true
  end

  # @param portals [Boolean]
  # @return [void]
  def boot(portals:)
    File.write("#{@dir}/bus.conf", <<~XML)
      <!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
       "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
      <busconfig><type>session</type><listen>#{@address}</listen>
        <policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/>
          <allow own="*"/></policy></busconfig>
    XML
    @pid = Process.spawn('dbus-daemon', '--nofork', "--config-file=#{@dir}/bus.conf", %i[out err] => File::NULL)
    100.times { File.socket?("#{@dir}/bus") ? break : sleep(0.05) }
    return unless portals

    @bus = DBus::BusConnection.new(@address)
    @bus.object_server.export(Desktop.new(self))
    @bus.object_server.export(App.new(self))
    %w[org.freedesktop.portal.Desktop io.github.mvysny.Puri].each { @bus.request_name(_1) }
    main = DBus::Main.new
    main << @bus
    @thread = Thread.new { main.run }
  end

  # @param token [String] what GNOME hands over for the focus
  # @return [void]
  def press(token)
    emit('/org/freedesktop/portal/desktop', SHORTCUTS, 'Activated',
         ['o', session], %w[s open], ['t', 1], ['a{sv}', { 'activation_token' => ['s', token] }])
  end

  # The user changes the keys in GNOME's Settings.
  #
  # @param shortcuts [Array<Array(String, String)>]
  # @return [void]
  def change(shortcuts)
    self.shortcuts = shortcuts
    emit('/org/freedesktop/portal/desktop', SHORTCUTS, 'ShortcutsChanged', ['o', session], ['a(sa{sv})', bound])
  end

  # @return [Array, nil] {#shortcuts}, as the portal sends them
  def bound
    shortcuts&.map do |id, keys|
      [id, { 'description' => ['s', 'Open Puri'], 'trigger_description' => ['s', "Press #{keys}"] }]
    end
  end

  # @param path [String]
  # @param interface [String]
  # @param name [String]
  # @param params [Array<Array(String, Object)>] each with its D-Bus type
  # @return [void]
  def emit(path, interface, name, *params)
    signal = DBus::Message.new(DBus::Message::SIGNAL)
    signal.path = path
    signal.interface = interface
    signal.member = name
    signal.sender = @bus.unique_name
    params.each { |type, value| signal.add_param(type, value) }
    @bus.message_queue.push(signal)
  end

  # @return [void]
  def stop
    @thread&.kill&.join
    @bus&.message_queue&.socket&.close
    Process.kill('TERM', @pid)
    Process.wait(@pid)
    FileUtils.rm_rf(@dir)
  end
end
