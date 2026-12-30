# Puri

A privacy-first, Siri-style desktop assistant for Linux and GNOME.
A global shortcut pops up a search bar; you type, and the bar grows into a streamed conversation,
with every earlier conversation one click away in the same window.
It reads your Thunderbird mail and calendar and your documents, keeps notes, drafts a mail or an
event for you to send, and can search the web, but never opens a URL, and the model runs on
hardware you own.

The web page, [puri-ai.de](https://puri-ai.de), shows it at work and lists everything that
leaves your computer.

[Pikuri](https://github.com/mvysny/pikuri) owns the agent loop, the LLM transport and most tools.
Puri adds what it takes to run it on a desktop and serve you there: the popup window, the
conversation history beside it, and the resident process that keeps the agent warm.

The name is *pikuri* with the middle dropped; it rhymes with Siri and with Kuri, pikuri's pika
mascot. "Ask Puri."

**Status:** the UI is done, and the model answers through pikuri. It can search the web, read
your Thunderbird mail, contacts and calendar, search, read and take notes in your documents, and
find places and car routes on OpenStreetMap, with a map under the answer, tell the weather, and
play your music in Rhythmbox. The plan lives in `design/ideas/`.

## Install

To use Puri, follow the [install guide](https://puri-ai.de/install.html): the packages, the two
models, Puri, and its config, with a check after each step; the chat model runs in a
[llama-server of yours](https://puri-ai.de/server.html). In a clone, `bin/setup` does each
step that needs no `sudo`, asking first, and, run again, checks them all and says what's missing.
[Choose a model](https://puri-ai.de/models.html) covers a smarter model than the guide's, which
computer runs which, and a home server over Tailscale. The rest of this README is for working on
Puri.

## Develop

Linux and GNOME only. GTK4, libadwaita and libshumate, the map widget, come from the distro's
packages, never from gems. On Ubuntu:

```sh
sudo apt install ruby ruby-bundler ruby-dev build-essential ruby-gtk4 gir1.2-adw-1 gir1.2-shumate-1.0 libgtk-4-bin ripgrep
```

On Fedora, whose `libadwaita`, `libshumate` and `gtk4` packages hold what Ubuntu splits into
`gir1.2-*` and `libgtk-4-bin`:

```sh
sudo dnf install ruby rubygem-bundler ruby-devel libffi-devel gcc make redhat-rpm-config rubygem-gtk4 libadwaita libshumate gtk4 ripgrep
```

Then:

```sh
bundle config set --local path vendor/bundle
bundle install
exe/puri --dummy
```

`exe/puri --dummy` runs a canned backend, with no config and no model: `search`, `note`, `table`,
`long`, `coffee`, `drive`, `weather`, `fail`, `mail`, or `calendar` plus `reschedule` in a
question walk the paths the tools will take. Plain `exe/puri` runs the real one, on
`~/.config/puri/config.json`: its first start writes it, from `docs/config.json`, and Ctrl+comma opens
the settings that edit it; the doc comment on `Core::Config` has every key.
As shipped, it looks for a `llama-server` on http://127.0.0.1:8080; dictation is off until
it has a [whisper-server](https://puri-ai.de/dictation.html). Escape hides the window, running `exe/puri` again
brings it back, and Ctrl+Q quits it, as does `gapplication action io.github.mvysny.Puri quit`.

To test the integrations against the real programs, install them too: Rhythmbox, which the music
specs run headless and are skipped without, and Thunderbird, dovecot and LibreOffice for pikuri's
[mail testbed](https://github.com/mvysny/pikuri/blob/master/pikuri-thunderbird/design/architecture.md),
a made-up mailbox that a real Thunderbird indexes, never your own mail. On Ubuntu, whose dovecot starts
a mail server once installed, which the testbed doesn't use:

```sh
sudo apt install rhythmbox rhythmbox-plugins libgtk-3-bin dbus-daemon dovecot-imapd libreoffice
sudo systemctl disable --now dovecot.service dovecot.socket
sudo snap install thunderbird
```

On Fedora:

```sh
sudo dnf install rhythmbox gtk3 dbus-daemon thunderbird dovecot libreoffice
```

Fedora's Thunderbird has its search off by default, so in a profile of your own turn it on: *Settings →
General → Turn on search across all email accounts*. The testbed does so itself.

`bundle exec rake` runs the specs, rubocop, the type signatures and the doc checks, as CI does.
`AGENTS.md` has the module map, the conventions and the rest of the commands; `design/` the
architecture, the decisions and the research behind them.

## License

MIT
