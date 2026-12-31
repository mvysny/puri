# frozen_string_literal: true

require 'dbus'
require 'fileutils'
require 'tmpdir'

# GNOME's compositor without a screen, on a session bus of its own, with a scratch home: what an
# installed Puri needs to open its window, and real keys typed into it.
#
#   desktop = HeadlessDesktop.new
#   pid = desktop.spawn('flatpak', 'run', 'io.github.mvysny.Puri')
#   desktop.type("hello\n")
#   desktop.press('ctrl', 'q')
#   desktop.log    # what mutter and all it spawned wrote
#   desktop.stop
#
# The bus can start no service, or the desktop's portals would come up on it: with none there,
# libadwaita gives up on the settings portal at once. Flatpak's own portal, which makes a sandbox
# inside an app's, is started by hand.
class HeadlessDesktop
  # @return [Array<String>] where Fedora and Ubuntu have it
  PORTALS = %w[/usr/libexec/flatpak-portal /usr/lib/flatpak/flatpak-portal].freeze

  # @return [Hash{String => Integer}] Linux's key codes, of a US keyboard
  KEYS = { 'ctrl' => 29, "\n" => 28, ' ' => 57 }
         .merge({ 16 => 'qwertyuiop', 30 => 'asdfghjkl', 44 => 'zxcvbnm' }
         .flat_map { |first, row| row.each_char.with_index(first).to_a }.to_h).freeze

  # @return [String]
  REMOTE = 'org.gnome.Mutter.RemoteDesktop'

  # @return [String] the scratch home
  attr_reader :home

  def initialize
    @dir = Dir.mktmpdir('puri-desktop')
    @home = File.join(@dir, 'home')
    @pids = []
    FileUtils.mkdir_p([File.join(@home, '.config'), File.join(@home, 'Documents')])
    File.write(File.join(@home, '.config', 'user-dirs.dirs'), %(XDG_DOCUMENTS_DIR="$HOME/Documents"\n))
    File.write(File.join(@dir, 'bus.conf'), <<~XML)
      <!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
       "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
      <busconfig>
        <type>session</type>
        <listen>unix:path=#{@dir}/bus</listen>
        <policy context="default">
          <allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/>
        </policy>
      </busconfig>
    XML
    start
  rescue StandardError
    warn log
    stop
    raise
  end

  # Starts a program on this desktop; {#stop} ends it, if it hasn't.
  #
  # @param command [Array<String>]
  # @param options [Hash{Symbol => Object}] `Process.spawn`'s
  # @return [Integer] its pid
  def spawn(*command, **options)
    Process.spawn(env, *command, in: File::NULL, %i[out err] => [log_path, 'a'], **options).tap { @pids << _1 }
  end

  # @return [Hash{String => String, nil}] for a program that is to run on this desktop
  def env
    flatpaks = ENV['FLATPAK_USER_DIR'] ||
               File.join(ENV['XDG_DATA_HOME'] || File.join(Dir.home, '.local', 'share'), 'flatpak')
    # Without Bundler's variables: Flatpak would pass them on to Puri's Ruby, which has a bundle of its own.
    outside = Bundler.unbundled_env
    ENV.to_h { |name, _| [name, outside[name]] }.merge(
      'HOME' => @home, 'FLATPAK_USER_DIR' => flatpaks,
      'XDG_RUNTIME_DIR' => @dir, 'DBUS_SESSION_BUS_ADDRESS' => "unix:path=#{@dir}/bus",
      'WAYLAND_DISPLAY' => 'puri-smoke', 'GSETTINGS_BACKEND' => 'memory', 'DISPLAY' => nil,
      'XDG_CONFIG_HOME' => nil, 'XDG_DATA_HOME' => nil, 'XDG_CACHE_HOME' => nil, 'XDG_STATE_HOME' => nil
    )
  end

  # @param text [String] lowercase letters, spaces and newlines
  # @return [void]
  def type(text) = text.each_char { press(_1) }

  # Presses keys together, and lets them go.
  #
  # @param keys [Array<String>] of {KEYS}
  # @return [void]
  def press(*keys)
    codes = keys.map { KEYS.fetch(_1) }
    codes.each { @remote.NotifyKeyboardKeycode(_1, true) }
    codes.reverse_each { @remote.NotifyKeyboardKeycode(_1, false) }
  end

  # @return [String]
  def log = File.exist?(log_path) ? File.read(log_path) : ''

  # @return [void]
  def stop
    @bus&.message_queue&.socket&.close
    @pids.reverse_each do |pid|
      Process.kill('TERM', pid)
      Process.wait(pid)
    rescue Errno::ESRCH, Errno::ECHILD # the spec has waited for it
      nil
    end
    FileUtils.rm_rf(@dir)
  end

  # @param what [String] what the error names
  # @param seconds [Numeric]
  # @yieldreturn [Object] whether it's there
  # @return [Object] what the block returned
  def wait_for(what, seconds = 60)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + seconds
    until (found = yield)
      raise "no #{what} after #{seconds} s" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.1
    end
    found
  end

  private

  # @return [String]
  def log_path = File.join(@dir, 'log')

  # @return [void]
  def start
    spawn('dbus-daemon', '--nofork', "--config-file=#{@dir}/bus.conf")
    wait_for('session bus', 10) { File.socket?(File.join(@dir, 'bus')) }
    spawn(PORTALS.find { File.executable?(_1) } || PORTALS.first)
    spawn('mutter', '--headless', '--wayland', '--no-x11', '--wayland-display=puri-smoke',
          '--virtual-monitor=1280x900')
    @bus = DBus::BusConnection.new("unix:path=#{@dir}/bus")
    names = @bus['org.freedesktop.DBus']['/org/freedesktop/DBus']['org.freedesktop.DBus']
    wait_for('mutter', 20) { names.NameHasOwner(REMOTE) }
    wait_for("Flatpak's portal", 10) { names.NameHasOwner('org.freedesktop.portal.Flatpak') }
    # The session, and with it the keyboard, lives as long as this connection.
    session = @bus[REMOTE]['/org/gnome/Mutter/RemoteDesktop'][REMOTE].CreateSession
    @remote = @bus[REMOTE][session]["#{REMOTE}.Session"]
    @remote.Start
    # mutter has no keyboard until the first key, and without one no window gets the focus.
    press('ctrl')
  end
end
