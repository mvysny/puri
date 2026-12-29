#!/usr/bin/env ruby
# frozen_string_literal: true

# Writes the gems of the manifest beside it as flatpak-builder's sources, each with its hash, since
# the build itself has no network:
#
#   flatpak/sources.rb gems          # gems.json: Gemfile.lock's, without development and test
#   flatpak/sources.rb ruby-gnome    # ruby-gnome.json: the newest release, asked of rubygems.org
#
# `rake flatpak` writes the first before each build, so git ignores it. The second is GTK's binding
# with what it needs, which the Gemfile leaves to the distro (AGENTS.md); it is committed, as no
# lockfile holds its versions, and `rake flatpak:ruby_gnome` raises them.

ENV['BUNDLE_GEMFILE'] = File.expand_path('../Gemfile', __dir__)
require 'bundler'
require 'json'
require 'net/http'

# @return [String] the only platform built so far, with its prebuilt nokogiri and sqlite3
PLATFORM = 'x86_64-linux-gnu'

# @return [Array<String>] in ruby-gnome's dependencies, but Ruby brings them itself
WITH_RUBY = %w[fiddle json rake].freeze

# @param file [String] the gem's, without `.gem`
# @param sha256 [String]
# @param dest [String] a folder in the build
# @return [Hash]
def gem_source(file, sha256, dest)
  { type: 'file', url: "https://rubygems.org/downloads/#{file}.gem", sha256:, dest: }
end

# @return [Array<Hash>] the bundle's sources: a file per gem of rubygems.org's, and a checkout per
#   repository, where `bundle install` would have put it
def bundle
  definition = Bundler.definition
  names = definition.dependencies.select { _1.groups.include?(:default) }.map(&:name)
  locked = definition.locked_gems.specs.group_by(&:name)
  sums = File.read(Bundler.default_lockfile).scan(/^  (\S+) \((\S+)\) sha256=(\h{64})$/)
             .to_h { |name, version, sum| ["#{name}-#{version}", sum] }
  picked = {}
  while (name = names.shift)
    next if picked.key?(name) || !locked.key?(name)

    all = locked.fetch(name)
    picked[name] = all.find { _1.platform.to_s == PLATFORM } || all.first
    names.concat(picked[name].dependencies.map(&:name))
  end
  git, gems = picked.values.partition { _1.source.is_a?(Bundler::Source::Git) }
  checkouts = git.map(&:source).uniq.map do |source|
    folder = "#{File.basename(source.uri, '.git')}-#{source.revision[0, 12]}"
    { type: 'git', url: source.uri, commit: source.revision, dest: "vendor/bundle/ruby/4.0.0/bundler/gems/#{folder}" }
  end
  gems.sort_by(&:name).map { gem_source(_1.full_name, sums.fetch(_1.full_name), 'vendor/cache') } + checkouts
end

# @param name [String] a gem
# @param seen [Hash{String => Hash}] what rubygems.org says of each, in the order to install them
# @return [Hash{String => Hash}] `seen`
def newest(name, seen = {})
  return seen if seen.key?(name) || WITH_RUBY.include?(name)

  gem = JSON.parse(Net::HTTP.get(URI("https://rubygems.org/api/v1/gems/#{name}.json")))
  gem['dependencies']['runtime'].each { newest(_1['name'], seen) }
  seen[name] = gem
  seen
end

what = ARGV.first
sources =
  case what
  when 'gems' then bundle
  when 'ruby-gnome'
    newest('gtk4').map { |name, gem| gem_source("#{name}-#{gem['version']}", gem['sha'], 'gems') }
  else abort 'usage: flatpak/sources.rb gems|ruby-gnome'
  end
File.write(File.join(__dir__, "#{what}.json"), "#{JSON.pretty_generate(sources)}\n")
puts "flatpak/#{what}.json: #{sources.size} sources"
