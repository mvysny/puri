# frozen_string_literal: true

# Puri as a Flatpak, from this checkout as it is now, uncommitted changes too, into one file:
#
#   rake flatpak               # => build/puri.flatpak
#   rake flatpak:repo          # => build/repo, to install from: the same without packing it into a file
#   rake flatpak:smoke         # tests the installed one: spec/smoke/flatpak_smoke.rb
#   rake flatpak:ruby_gnome    # raises GTK's binding to its newest release, in flatpak/ruby-gnome.json
#
# It installs and uploads nothing. What it downloads and compiles stays in .flatpak-builder/, so only
# the first build takes long, some four minutes. flatpak/io.github.mvysny.Puri.yml is the manifest,
# and design/ideas/flatpak.md says what is in it so far.

require 'fileutils'

namespace :flatpak do
  id = 'io.github.mvysny.Puri'
  manifest = "flatpak/#{id}.yml"
  # "0.2 (1a2b3c4)": the version, and the commit that RELEASING.md tags, `-dirty` with anything uncommitted,
  # new files too, as the build takes them.
  which = lambda do
    version = File.read('lib/puri/version.rb')[/VERSION = '(.+)'/, 1]
    dirty = `git status --porcelain`.empty? ? '' : '-dirty'
    "#{version} (#{`git rev-parse --short HEAD`.strip}#{dirty})"
  end

  # Each time, so that the Flatpak never has other gems than the lockfile; it takes no network.
  task :gems do
    ruby 'flatpak/sources.rb', 'gems'
  end

  desc "Raise the Flatpak's GTK binding to the newest ruby-gnome on rubygems.org"
  task :ruby_gnome do
    ruby 'flatpak/sources.rb', 'ruby-gnome'
  end

  desc 'Build Puri as a Flatpak into build/repo, to install from, without packing it into a file'
  task repo: :gems do
    # Bundler's variables would follow into the sandbox, whose Ruby has a bundle of its own.
    Bundler.with_unbundled_env do
      # flatpak-builder wants the runtime too, which installing the SDK doesn't bring.
      version = File.read(manifest)[/^runtime-version: '(\d+)'/, 1]
      needed = %w[org.gnome.Sdk org.gnome.Platform].map { "#{_1}//#{version}" }
      missing = needed.reject { system('flatpak', 'info', _1, out: File::NULL, err: File::NULL) }
      missing.empty? or
        abort "The build needs #{missing.join(' and ')}, not installed, or flatpak itself isn't. To get it:\n" \
              '  flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo' \
              "\n  flatpak install --user flathub #{missing.join(' ')}"
      FileUtils.rm_rf('build')
      built = which.call
      sh 'flatpak-builder', '--user', '--state-dir=.flatpak-builder', '--disable-rofiles-fuse',
         "--subject=Puri #{built}", '--repo=build/repo', 'build/app', manifest
      File.write('build/version', built)
    end
  end

  desc 'Test the Flatpak installed for this user, or in FLATPAK_USER_DIR, headless'
  RSpec::Core::RakeTask.new(:smoke) { _1.pattern = 'spec/smoke/flatpak_smoke.rb' }

  task build: :repo do
    Bundler.with_unbundled_env do
      # With Flathub's address in it, so that installing it fetches the runtime.
      sh 'flatpak', 'build-bundle', '--runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo',
         'build/repo', 'build/puri.flatpak', id, 'stable'
    end
    puts "\nBuilt build/puri.flatpak, Puri #{File.read('build/version')}, " \
         "#{File.size('build/puri.flatpak') / 1_000_000} MB. To try it:\n  " \
         "flatpak install --user build/puri.flatpak\n  flatpak run #{id} --dummy"
  end
end

desc 'Build Puri as a Flatpak, build/puri.flatpak; it installs nothing'
task flatpak: 'flatpak:build'
