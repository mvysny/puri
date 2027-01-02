# frozen_string_literal: true

require 'json'
require 'tmpdir'
require_relative '../../support/fake_portal'

RSpec.describe Puri::Setup::GlobalShortcut do
  around do |example|
    Dir.mktmpdir('puri-shortcut') do |home|
      @home = home
      @portal = FakePortal.start
      example.run
    ensure
      @shortcut&.close
      @portal&.stop
    end
  end

  before { skip 'dbus-daemon is not installed' unless @portal }

  # @return [Puri::Setup::GlobalShortcut] as a Puri that has just started has it
  def started
    @shortcut&.close
    @shortcut = described_class.new(address: @portal.address, env: { 'XDG_STATE_HOME' => @home }).tap(&:start)
  end

  # @param shortcut [Puri::Setup::GlobalShortcut]
  # @return [Puri::Setup::Check]
  def check(shortcut)
    raw = JSON.parse(File.read(Puri::Core::Config::EXAMPLE)).merge('documents' => { 'folder' => @home })
    Puri::Setup::Checks.new(Puri::Core::Config.from_h(raw), sandboxed: true, shortcut:).run(:shortcut).first
  end

  # @param token [String]
  # @return [String, nil] the token Puri was activated with
  def pressed(token)
    @portal.press(token)
    @portal.activations.pop(timeout: 5)
  end

  it "asks for nothing until the user wants it, then opens Puri on the key, with GNOME's token for the focus" do
    shortcut = started
    todo = check(shortcut)
    assert_equal ['todo', 'Use Super+Alt+Space'], [todo.state, todo.action]
    assert_empty @portal.calls

    done = todo.fix.call
    assert_equal 'done', done.state
    assert_match(/\AAlt\+Super\+Space opens Puri\. Change it in GNOME's Settings.*keep Autostart on/, done.text)
    assert_equal [['BindShortcuts', 'LOGO+ALT+space'], ['RequestBackground', %w[puri --gapplication-service]]],
                 @portal.calls
    assert_equal 't0k3n', pressed('t0k3n')
  end

  it "binds it again at the next start, by itself, and leaves GNOME's Autostart as the user has it" do
    started.choose
    @portal.calls.clear
    assert_equal 'done', check(started).state
    assert_equal ['BindShortcuts'], @portal.calls.map(&:first)
    assert_equal 'again', pressed('again')
  end

  it 'takes a Cancel for a no, and asks again only when the user wants it' do
    @portal.shortcuts = nil
    assert_equal 'todo', check(started).fix.call.state
    @portal.calls.clear
    assert_equal 'todo', check(started).state
    assert_empty @portal.calls

    @portal.shortcuts = [['open', '<Super>p']]
    assert_match(/\ASuper\+P opens Puri\./, check(@shortcut).fix.call.text)
  end

  it "follows the keys as the user changes them in GNOME's Settings" do
    shortcut = started
    shortcut.choose
    @portal.change([['open', '<Super>F4']])
    eventually { shortcut.found.keys == 'Super+F4' }
    @portal.change([])
    eventually { shortcut.found.state == :off }
    assert_match(/No key opens Puri.*give it one/, check(shortcut).text)
    assert_nil check(shortcut).action, 'GNOME would not ask again'
    assert_equal :off, started.found.state
  end

  it 'says that the key works only while Puri runs, when GNOME refuses to start it at login' do
    @portal.at_login = false
    started.choose
    assert_equal 'note', check(@shortcut).state
    assert_match(/only while it runs.*run in the background/, check(@shortcut).text)
  end

  it 'tells how to bind a key by hand on a desktop with no such portal' do
    @portal.stop
    @portal = FakePortal.start(portals: false)
    note = nil
    _, err = capture_io { note = check(started).fix.call }
    assert_match(/no global shortcut/, err)
    assert_equal 'note', note.state
    assert_match(/Custom Shortcuts, with this command:\ngapplication launch io\.github\.mvysny\.Puri\z/, note.text)
  end

  # @yieldreturn [Boolean]
  # @return [void]
  def eventually
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 5
    sleep 0.02 until yield || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
    assert yield
  end
end
