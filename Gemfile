# frozen_string_literal: true

source 'https://rubygems.org'

ruby '>= 3.3'

# GTK4 and libadwaita are deliberately absent: they come from apt (`ruby-gtk4`, `gir1.2-adw-1`),
# and `require 'gtk4'` finds apt's copy under `bundle exec` anyway. Listed here, Bundler would
# compile the whole Ruby-GNOME stack from source (AGENTS.md, Conventions).

# One loader at lib/, eager-loaded at boot: a dependency between our files is a constant name.
gem 'zeitwerk', '~> 2.8'

# Core renders the model's Markdown into Pango markup, as pikuri-web renders it into HTML; GFM
# input, since LLMs write backtick fences and pipe tables.
gem 'kramdown', '~> 2.5'
gem 'kramdown-parser-gfm', '~> 1.1'
# Cuts the streamed Markdown into final kramdown blocks, so a reply converts each block once.
gem 'streaming-markdown-parser', '~> 0.1'

# pikuri on its git master, for pikuri-thunderbird's fixes past the 0.2.0 release and a message's
# `extra`, a tool's own data saved with it; back to rubygems at the next one. Gemfile.lock pins the
# commit; `bundle update pikuri-core` moves it. One checkout for all, since every pikuri gem pins
# `pikuri-core = <exact version>` in lockstep, and the workshop below takes them at `~> 0.2.0`.
# pikuri-web brings `web_search` and `web_read_cached`, and with them nokogiri; pikuri-html
# registers the HTML → Markdown extractor.
# pikuri-thunderbird reads the local Thunderbird profile's mail, contacts and calendar, and hands a
# drafted mail or event to Thunderbird's own UI; it brings sqlite3 and mail (parse-only).
# pikuri-pdf is the PDF extractor for a machine with no container runtime (`D_extractors`); it
# brings pdf-reader, pure Ruby. pikuri-fileindex brings `fileindex_search` and `fileindex_read`
# over the desktop's own file index (GNOME's localsearch, or recoll), which already holds the
# PDFs' and office files' text; it brings no gem.
git 'https://github.com/mvysny/pikuri.git', branch: 'master' do
  gem 'pikuri-core'
  gem 'pikuri-fileindex'
  gem 'pikuri-html'
  gem 'pikuri-pdf'
  gem 'pikuri-thunderbird'
  gem 'pikuri-web'
  gem 'pikuri-workspace'
end

# The conversations Core hosts: their agents and turns, the folder they are saved in, the titler
# and the per-server request throttle. A workshop gem, on its git master;
# `bundle update pikuri-conversations` moves the pin. pikuri-extractors converts office files and
# PDFs in a networkless container, the extractor wired when podman or docker is installed
# (`D_extractors`); it brings no gem.
git 'https://github.com/mvysny/pikuri-workshop.git', branch: 'master' do
  gem 'pikuri-conversations'
  gem 'pikuri-extractors'
end

# Core::Config, ported from pikuri-web with its gems: tomlrb parses the TOML (pure Ruby, MIT, no
# dependencies; toml-rb drags in the unlicensed, abandoned citrus), typemap maps it onto the
# config's Data classes, checking every value against its YARD type. typemap reads those types
# from sig/puri.rbs through rbs's parser, which makes rbs a runtime gem (~0.2 s of `require`).
gem 'rbs', '~> 4.2'
gem 'tomlrb', '~> 3.0'
gem 'typemap', '~> 0.1'

# `play_music` drives Rhythmbox over the session bus (`D_music`). Pure Ruby, so Core stays free of
# GLib, which Gio would load (spec/boundaries_spec.rb).
gem 'ruby-dbus', '~> 0.25'

# Puri Web (`exe/puri-web`): Sinatra's routes on Puma, threaded, since each open event stream parks
# a thread; erubi is the ERB that escapes by default. Puma compiles a C extension, on the
# `ruby-dev` and `build-essential` the install's apt line already has. A group of its own, which the
# Flatpak leaves out.
group :web do
  gem 'erubi', '~> 1.13'
  gem 'puma', '~> 8.1'
  gem 'sinatra', '~> 4.2'
end

# The mic's clips go to the user's transcription server through a RubyLLM context of Core's own,
# not through pikuri, which has no transcriber (`D_dictation`); pikuri-core brings it anyway.
gem 'ruby_llm', '~> 2.2'

# Types are written once, as YARD tags; sord compiles them into the committed sig/puri.rbs, and
# `rake sig` fails on any tag sord cannot type. redcarpet renders the Markdown .yardopts selects.
group :development do
  gem 'rake', '~> 13.4'
  gem 'redcarpet', '~> 3.6'
  gem 'rubocop', '~> 1.92', require: false
  gem 'sord', '~> 7.1', require: false
  gem 'yard', '~> 0.9.45'

  # rubocop's parser. sord reads every bundled gem's rbi/, and parlour 9.1.2 (the latest, under
  # sord 7.1) can't parse prism 2's ("node after a sig must be a method definition").
  gem 'prism', '< 2', require: false
end

# rspec-core's structure with minitest's asserts; no rspec-expectations, no rspec-mocks.
group :test do
  gem 'minitest', '~> 6.0'
  gem 'rspec-core', '~> 3.13'
  gem 'simplecov', '~> 0.22', require: false
  # Drives Puri Web's Rack app in-process, no server and no socket.
  gem 'rack-test', '~> 2.3'
end
