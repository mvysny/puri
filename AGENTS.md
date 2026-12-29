# Puri — AGENTS.md

## What this is

A privacy-first, Siri-style desktop assistant for Linux and GNOME.
A global shortcut pops up a search bar; you type, and the bar grows into a streamed conversation,
with every earlier conversation one click away in the same window.
It reads your Thunderbird mail and calendar and your documents, keeps notes, drafts a mail or an
event for you to send, and can search the web, but never opens a URL, and the model runs on
hardware you own.

[Pikuri](https://github.com/mvysny/pikuri) owns the agent loop, the LLM transport and most tools.
Puri adds what it takes to run it on a desktop and serve you there: the popup window, the
conversation history beside it, and the resident process that keeps the agent warm.

## Promises

- **Private first.** What Puri reads reaches nobody the user didn't choose. Its tools break the lethal trifecta by design: the model chooses what to ask, never where it goes. *Search, never fetch*: the agent talks only to the configured search engines and the map and weather services, and opens no URL; every leg to a person or a page — a mail, an invite, a place opened from the map — waits on the user's click. No telemetry, no account.
- **Easy, the Apple way.** One shortcut brings Puri up, the running conversation and every earlier one in it. One Core, multiple heads: a desktop app at the machine, a page in a phone's browser, each drawing what Core decides, and whatever the user must see, an error included, shows where they are: in a dialog, in the page, or in the terminal they started Puri Web from. The model server is the one thing the user sets up (`D_model_server`), one file the guide hands them, and it stays loaded, for speed (`D_model_resident`); the rest works before they configure anything.
- **Yours, local first.** The source is open, the model runs on hardware the user owns, and their conversations and notes are plain files on their disk. No cloud by default: a hosted model is the user's conscious choice, and Puri says plainly that their conversations then leave.

## Design docs

| File | Owns | Loaded |
|---|---|---|
| `README.md` | the pitch, the developer setup, how to run | — |
| `docs/` | the web page at puri-ai.de, plain files GitHub Pages serves from `master`: the pitch, and the user's install guide (`install.html`, and `server.html` for the model server) with its commented `config.toml`; `spec/site_spec.rb` checks what the pages share | — |
| `AGENTS.md` (this) | promises, invariants, the module map, conventions, commands | every turn |
| `design/architecture.md` | how the pieces compose — wiring, dependency direction, threads, the flows; normative | lazy |
| `design/decisions.md` | why this and not that — `D_` entries, FAQ-shaped | lazy |
| `design/research.md` | what Siri, the GTK stack and the map services actually do — `R_` entries, each claim with provenance | lazy |
| `design/competitors.md` | what a user weighs Puri against, and where each stands against the promises; Siri placed, its behaviour `research.md`'s | lazy |
| `design/ideas/` | not yet decided — one file per idea, `ls` is the index, deleted on graduation | transient |
| doc comments | what one symbol does and why it is shaped so | at the symbol |

Every fact lives in exactly one of these; the others link to it.

## Invariants

- **Core, Protocol, Setup and Web never name GTK; Desktop and Web never name Pikuri, Core or each other.** Only `exe/puri` and `exe/puri-web` know both sides; `spec/boundaries_spec.rb` checks it. See `D_one_process`, `D_puri_web`.
- **Every argument, result and event crosses as JSON** (`Protocol.round_trip`), so splitting into two processes swaps only the connection.
- **Core's events reach widgets only through `BackendClient#deliver`**, the one hop onto the GTK main loop, **and Puri Web's pages only through `Feed#deliver`**, which renders each once.

## Module map

- `lib/puri/core/` — `Puri::Core`, the backend on `pikuri-conversations`: conversations, their display, the agent's tools, the mic's dictation; never GTK.
- `lib/puri/protocol/` — `Puri::Protocol`: the `Backend` methods Desktop and Web call, the JSON-able `Data` they and Core's events carry, and `Markup`, the markup in them.
- `lib/puri/desktop/` — `Puri::Desktop`, the GTK4 widgets and `BackendClient`, nothing else.
- `lib/puri/web/` — `Puri::Web`, Puri Web: the page a phone's or an iPad's browser gets from an always-on box, its event feed and its password gate, over Protocol alone.
- `web/` — Puri Web's page: its ERB view, and `public/` with the stylesheet, JavaScript written by hand with no build step, the manifest and the icons.
- `lib/puri/setup/` — `Puri::Setup`, what `bin/setup` checks and fixes, the install guide's steps as code; its first stage, which runs before `bundle install`, Ruby's stdlib alone.
- `exe/puri` — Puri Desktop's composition root: loads GTK, Adw and Shumate, wires Core to Desktop.
- `exe/puri-web` — Puri Web's: binds the port, builds Core for a user who isn't at the box (`Core::Head`), serves Web behind the password.
- `bin/setup` — installs Puri for the user, and, run again, is its doctor (`D_setup`).
- `data/` — what a desktop reads of Puri, for the Flatpak and `rake install` both: the desktop entry, the D-Bus service, the metainfo and the icon.
- `flatpak/` — Puri as a Flatpak, a bare one so far (`design/ideas/flatpak.md`): its manifest, and `sources.rb`, which lists the gems for it.
- `dev/` — development only, loaded by `exe/puri --dummy`, `exe/puri-web --dummy`, `rake eval`, `rake end_to_end_test` and the specs, never otherwise: `Puri::Dummy`, the canned backend the GTK specs drive, `Puri::Eval`, the model eval, and `Puri::EndToEndTest`, `bin/setup` on a fresh Ubuntu. Code a dev-only mode loads, never loose scripts.

## Conventions

- **Linux and GNOME only, Wayland first.** No macOS or Windows code paths; X11 works only where it comes for free.
- **Ruby, GTK4, libadwaita and libshumate from distro packages** — apt's `ruby` (pikuri needs ≥ 3.3), `ruby-gtk4`, `gir1.2-adw-1` and `gir1.2-shumate-1.0` loaded through GObject Introspection; a gem or binary apt does not ship waits on the owner.
- **`gtk4` stays out of the Gemfile:** Bundler would compile it from source, while `require 'gtk4'` finds apt's copy under `bundle exec` anyway; the gtk4-dev skill has the details.
- **Desktop and Web only draw:** ordering, titling, wording a tool line or a confirmation, rendering Markdown are Core's, and a client keeps view state only (`D_ruby_gtk4`); a feature that grows a client belongs in Core.
- **Prototype here:** a new tool or service starts in this repo, and may move to pikuri-workshop, rarely to pikuri itself, whenever a graduation round happens. What pikuri already does is fixed there, never patched around here; hosting conversations is `pikuri-conversations`' (`D_port_pikuri_web`).

## Commands

- `bundle exec rake` — the gate: specs, rubocop, `sig/puri.rbs` from the YARD tags, the doc tripwires.
- CI: `.github/workflows/ci.yml` runs the gate in `ubuntu:26.04` on apt's Ruby, then fails on a `sig/` diff.
- `bundle lock --add-checksums` — after any Gemfile change, or CI's frozen bundle rejects the lockfile.
- `bundle exec rake flatpak` — Puri as a Flatpak, `build/puri.flatpak`, on the GNOME SDK from Flathub; it installs nothing.
- `ADW_DISABLE_PORTAL=1 GDK_BACKEND=broadway BROADWAY_DISPLAY=:5 dbus-run-session -- exe/puri --dummy` — the app on Broadway, canned answers, on a bus of its own so a resident Puri doesn't take the launch; natively just `exe/puri`.
- `exe/puri-web --dummy` — Puri Web on the canned backend at http://127.0.0.1:7874/puri/, the password `dummy`; drive it with the Playwright MCP at a phone's size. For real, `exe/puri-web`, with a `[web]` password in the config.
- `bin/setup` — the setup and doctor; `spec/setup_spec.rb` runs it against a scratch home, with stand-ins for dpkg-query, localsearch, Hugging Face and the model server.
- `bundle exec rake end_to_end_test` — the real thing, headless: the guide's apt line, a clone of HEAD and `bin/setup` twice, on a fresh Ubuntu 26.04 in podman, then checked; `MODELS=1` downloads dictation's model too. No model server runs in it.
- `bundle exec rake install` / `uninstall` — the per-user D-Bus activation and the global shortcut (`HOTKEY`, `AUTOSTART=1`; README); `spec/install_spec.rb` runs it against a scratch home.
- GTK specs start their own `gtk4-broadwayd` on `:90`–`:99` unless `GDK_BACKEND` is set.
- `bundle exec rake eval` — the model eval, on a llama.cpp router against pikuri's demo world; `dev/puri/eval.rb` has a day's setup, `R_model_eval` the results.
- `design/verify_design_tripwires.sh` — the doc-layer tripwire.
- `python3 -m http.server -d docs` — the web page locally; it loads nothing from other sites, and its footer says so.

## Skills this project follows

- **Ruby:** YARD tags are the types (sord writes `sig/puri.rbs`, never hand-edited), rspec-core with minitest asserts, no mocks; the `ruby` skill.

- **Component-oriented:** self-sufficient components that reach their data directly, no MVC layers; the `cop` skill has the rules.
- **GTK4 dev, headless:** run, drive and screenshot the app on Broadway with Playwright; the `gtk4-dev` skill has the loop and the gotchas.

## Maintenance of this file

Loaded every turn; cap 34 KB, a module's own `AGENTS.md` 10 KB. Over it, in this order:
delete what has no home — status, history, class lists, what the code already says; trim
each line to its fact plus one clause and send the explanation home — why →
`design/decisions.md`, how across symbols → `design/architecture.md`, how in one symbol →
its doc comment, what upstream does → `design/research.md`; only then a module's own
`AGENTS.md`, peripheral modules first, never the core. Never paraphrase a lazy entry into a
line here. `design/verify_design_tripwires.sh` checks the caps and the cites.
