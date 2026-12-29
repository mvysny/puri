# frozen_string_literal: true

require 'spec_helper'
require 'open3'
require 'yaml'

# data/, what a desktop reads of Puri: the Flatpak installs these files as they are, and
# `rake install` with this checkout's `exe/puri` in them (`install_spec.rb`).
RSpec.describe 'the desktop files' do
  root = File.expand_path('..', __dir__)
  app_id = 'io.github.mvysny.Puri'

  # @param command [Array<String>]
  # @return [void]
  def assert_passes(*command)
    out, status = Open3.capture2e(*command)
    assert status.success?, "#{command.join(' ')}:\n#{out}"
  end

  it 'has a valid desktop entry' do
    assert_passes 'desktop-file-validate', "#{root}/data/#{app_id}.desktop"
  end

  it 'has valid metainfo' do
    assert_passes 'appstreamcli', 'validate', '--no-net', "#{root}/data/#{app_id}.metainfo.xml"
  end

  it 'runs what the Flatpak runs, under its id' do
    manifest = YAML.load_file("#{root}/flatpak/#{app_id}.yml")
    assert_equal app_id, manifest['id']
    desktop, service = %w[desktop service].map { File.read("#{root}/data/#{app_id}.#{_1}") }
    assert_includes desktop, "\nExec=/app/bin/#{manifest['command']}\n"
    assert_includes desktop, "\nIcon=#{app_id}\n"
    assert_includes service, "\nExec=/app/bin/#{manifest['command']} --gapplication-service\n"
    assert_includes service, "\nName=#{app_id}\n"
  end
end
