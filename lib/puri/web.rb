# frozen_string_literal: true

module Puri
  # Puri Web: the same Core, served as a page to a phone's or an iPad's browser from an always-on
  # box, a process of its own (`exe/puri-web`). It is a second client of {Protocol}, beside
  # {Desktop}, and names nothing else: never Core, Pikuri, GTK or Desktop
  # (`spec/boundaries_spec.rb`).
  #
  #   feed = Feed.new                                   # Core's events, as SSE frames to each tab
  #   core = …                                          # a Protocol::Backend, reporting to feed.deliver
  #   app = Gate.new(App.new(backend: core, feed:), password: 'a long passphrase')
  #
  # Every event is rendered into HTML once, in {Feed#deliver}, and fanned out to the tabs that
  # show its conversation; a tab that connects gets the whole conversation first, so a phone
  # that slept catches up by reconnecting. {Blocks} renders a transcript block, {Markup} the
  # markup inside one, {Conversations} the list of them. The page and its scripts are under
  # `web/`, written by hand with no build step.
  module Web
  end
end
