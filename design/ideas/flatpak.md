# Flatpak: one file from the GitHub release, sandboxed, for every distro

**Paused (owner, 2026-12-29), with a bare build that works.** `rake flatpak` makes
`build/puri.flatpak`, and `puri --dummy` runs in it ("The bare build"). Search and drafts, the two
likeliest to sink the idea, work from real sandboxes. The manifest has the search's policy; the drafts
still need a button in Desktop. "Where to go on" has the order.

Claims marked *(tried)* ran on 2026-12-29; *(docs)* come from a man page, a project's documentation
or its source; the rest is reasoning.

Goal (owner, 2026-12-28): a `.flatpak` on the GitHub release page that the user downloads and
installs by hand, on any Linux distro. The sandbox is an extra layer: it keeps buggy code from
doing random damage. It isn't what keeps the trifecta apart; the tools do that. Until then
`D_setup` stands: `bin/setup`, and no package.

## Decided (owner, 2026-12-29)

- **The Flatpak replaces `bin/setup` on the desktop,** one way to install and not two. The checkout
  stays for developing Puri.
- **The doctor runs in Puri's first screen, and the config has a window:** built, `D_settings_window`.
  What of its checks still needs the sandbox's way: "The checks in the sandbox".
- **Every distro is a target, and Ubuntu is one of them,** as the bundle brings the dependencies. But
  **GNOME only, for now**: the search needs its file index, the shortcut a portal.
- **Thunderbird from the host's packages and Ubuntu's snap,** the two pikuri reads today. Flathub's is
  postponed: the drafts reach it, but pikuri doesn't look for its profile.
- **The shortcut is postponed,** to be brainstormed: `Q_flatpak_shortcut`.

## Where to go on

1. **The drafts:** a button under the answer, which opens the draft through the OpenURI portal ("The way:
   a button"), its dialog tried first. pikuri needs no change, for these or for the search.
2. **The manifest's permissions:** the Thunderbird profile and the documents to read, `Notes` to write.
   The file index's policy is in.
3. **A run against a real model,** with the config copied by hand to
   `~/.var/app/io.github.mvysny.Puri/config/puri/config.json`, and with a Thunderbird from the host's
   packages, the one supported kind not tried.
4. **The first screen's checks:** "The checks in the sandbox".
5. The rest of "The holes": `whisper-cli` and the mic, the converters, Rhythmbox, GNOME Maps.
6. The release: a CI job that builds and tests it, the install guide, `bin/setup` gone, and `D_setup`
   and AGENTS.md's distro-packages convention with it.

The shortcut has to be settled before 6: `Q_flatpak_shortcut`.

## Not on Flathub

Decided (owner, 2026-12-28). Flathub's requirements, read that day: a manifest "must not contain
AI-generated or AI-assisted content", AI tools may not open or answer the submission, AI-written
code must be disclosed and may be refused for it, very young apps generally aren't accepted.
(<https://docs.flathub.org/docs/for-app-authors/requirements>) None of it binds a bundle of our own.

Two things Flathub would have given:

- **Updates.** A bare bundle never updates. `flatpak build-bundle --repo-url` makes installing it
  add a remote to update from *(docs)*: an OSTree repo as static files, perhaps on GitHub Pages.
- **The runtime.** The bundle doesn't hold the GNOME runtime; `--runtime-repo` names where to get
  it *(docs)*, and that is Flathub, so the user's machine still fetches from there.

## What the sandbox buys

- Puri's own code, its gems and their native parsers can't touch `~/.ssh`, the browser's profile or
  the rest of the home.
- Today's rule that Puri writes only in `Notes/` holds in Ruby alone. Mounting the documents folder
  `:ro` and its `Notes` `:create` would have the kernel hold it too. The same for the mail:
  the Thunderbird profile `:ro`.
- It can't enforce *search, never fetch*: network access is all or nothing.

## The holes

| Need | In the sandbox |
|---|---|
| llama-server, whisper-cli | llama-server is the user's own, outside the bundle, reached over the network (`D_model_server`). whisper-cli: bundle a Vulkan build, `--device=dri`; Vulkan on NVIDIA's driver is untried |
| Office files and PDFs (`D_extractors`) | No podman. `flatpak-spawn --sandbox --no-network` *(docs)* runs bundled parsers with no network and no files: the same isolation, for every user |
| Document search | TinySPARQL's portal works *(tried)*, with pikuri's queries as they are: "Search through the portal". It grants by graph, not by folder, so Puri could read the text of every document indexed, and `Roots` stays the only gate. Needs localsearch on the host |
| Documents folder | `xdg-documents:ro`, `xdg-documents/Notes:create`; another `folder` in the config needs a `flatpak override` |
| Reading Thunderbird | each profile root `:ro`: `~/.thunderbird` and the snap's |
| Drafts, replies, `.ics` | pikuri runs `thunderbird <file>`, which isn't there. The OpenURI portal does it, for the snap and Flathub's *(tried)*: "Drafts through the portal" |
| Rhythmbox | talk to its bus names |
| Mic | the PipeWire or PulseAudio socket; `pw-record` is in the GNOME runtime *(tried)* |
| Shortcut, autostart | the GlobalShortcuts (GNOME 48 and later) and Background portals, in place of `Setup::Install`'s gsettings and files |
| GNOME Maps | `Gio::AppInfo.all` won't list the host's; Maps takes `geo:` and `maps:` URIs, perhaps through the portal |

Never `flatpak-spawn --host`: it runs anything on the host, and the sandbox is then for show.

## Search through the portal

Tried on Fedora 45 (TinySPARQL and LocalSearch 3.12.0), on the desktop's own index, with the
`tinysparql` command of the GNOME runtime 51, the one pikuri runs. The portal shows an app only the
graphs its policy names, so the manifest grants three, `default` being the portal's word for the
unnamed graph *(its man page)*:

| Policy | pikuri's search, its queries unchanged |
|---|---|
| `tracker:Documents` and `tracker:FileSystem` | "Access to graph is disallowed 'DEFAULT'", though the check whether the index is ready passes |
| `default` alone | no hits, and no error |
| all three | the same hits in the same order as on the host |

- **`default` shows nothing of the user's:** it holds the index's own schema, classes and properties
  *(tried)*. Pictures, music, videos and software stay hidden with all three.
- **A photo or a song is found by its file name only.** On the host it is found by its title too, as
  that is in `tracker:Pictures` or `tracker:Audio`, which the manifest doesn't grant.
- **Don't name the graphs in pikuri's queries instead:** it works in the sandbox with two graphs, but
  loses those titles for everyone outside it, and a full-text match in a graph that isn't granted is
  refused.
- Not tried: another host's portal, Ubuntu 26.04's above all, and the search from Puri's own bundle. The
  word `default` is no worry there: Fedora 36's man page has it already.

## Drafts through the portal

Tried on Ubuntu 26.04 in a VM, on a headless GNOME session, from a probe Flatpak on the GNOME runtime
51, with Thunderbird 162 as Ubuntu's snap and then as Flathub's `org.mozilla.thunderbird`, and a
dummy profile of two accounts. `OpenURI.OpenFile` takes the file as an open file descriptor:

- **A reply's `.eml` opens as a compose window,** from the identity its `From` names, not the default
  one, with its Cc, `References` and quote. **An `.ics` opens the import wizard** with the event in
  it. A `mailto:` opens a compose window too. The same on both.
- **The file can stay in Puri's own cache,** as the portal shares that one file. So no draft needs write
  access to Thunderbird's folders, and the profile's mount is `:ro` and nothing more.
- **Thunderbird needn't run:** the portal starts it (tried with the snap).
- **The answer 0 means handed over, not opened:** the portal gave it also when nothing opened in the
  Thunderbird being watched, whose profile wasn't its default one. Puri can't tell the model that a
  window is up.

Mozilla's own D-Bus remote, `OpenURL` on `org.mozilla.thunderbird.<profile>`, is no way: AppArmor
refuses a Flatpak's call to the snap (tried; Flathub's takes it), and Ubuntu's Thunderbird is the
snap. **Not tried: a Thunderbird from the host's packages,** such as Fedora's rpm. It has no sandbox to be
in the way, so it should be the easy one.

### Which app gets it

Never Thunderbird by name. From the source of xdg-desktop-portal 1.22.2 *(docs)*, the dialog itself
*(tried)*:

- **A `mailto:` goes straight to the default mail app,** however many there are.
- **A file, `.eml` or `.ics`, asks as soon as two apps take its type:** "Open With", the default
  preselected. An app picked three times is then used without asking, whatever the default is. With one
  app nothing is asked.
- **For an `.ics` the dialog is likely,** as GNOME Calendar takes the type too, and gnome-session 51 makes
  it the default. The same list gives `message/rfc822` to Epiphany.

It matters beyond convenience: pikuri grades the drafts as reviewed by the user, which holds only while
the app shows every field it sends (pikuri's `D_thunderbird_handoff`). See `Q_draft_app`.

### The way: a button

The draft waits under the answer as a button, "Reply to mira@lumo.example: “Re: Plans”", and opens when
the user clicks it (owner, 2026-12-29). Most of it is there, for a remote head: `Core::Handoff::OFFER`
saves the draft's URI with the tool's result, and Core draws a `Protocol::Handoff` from it, live and
replayed.

Why not open the draft at once, as `Launcher` does today:

- **A failure or a cancelled dialog has a place to show,** by the button, and the user clicks again. The
  tool answers before anybody knows whether the portal took the draft.
- **pikuri's texts are true as they are:** "Offered the user this draft to open in their own mail app". So
  its idea of loosening them isn't needed.
- **No dialog comes up while the user does something else,** and every leg to a person waits on their
  click, as AGENTS.md promises.
- An old conversation keeps its drafts.

It costs a click a draft.

**What to build:**

- **Core:** `Head::LOCAL` offers too. Today `Head#offers?` is `!local`. The tool line then already says
  "Drafted a mail" and not "Draft opened in Thunderbird".
- **Desktop:** a widget for `Protocol::Handoff`, which it doesn't draw yet. On a click:
  - a new mail's `mailto:` goes to `Gtk::UriLauncher`;
  - an event's `.ics`, from `Backend#event_file`, goes through a temp file to `Gtk::FileLauncher`;
  - a reply goes the same way as an `.eml`. As a `mailto:` it would leave from the default identity with
    its quote broken (pikuri's `design/architecture.md`, "Hand-off mechanics").
- **Protocol:** a method beside `event_file` for that `.eml`, which Core builds with pikuri's `ReplyDraft`.
  The URI carries the sender's address and not their name, so check that the compose window still has the
  name.

**Whoever asks the portal must stay on the bus.** When the caller leaves, the portal closes the dialog
*(docs: `on_peer_disconnect`)*. That rules out commands: the runtime's `xdg-open` makes the call and exits
without waiting for the answer *(docs, flatpak-xdg-utils)*, and `gdbus call` exits after its call too.
Neither was run. Desktop stays, and GTK's two launchers are in the Ruby binding. In a sandbox the file one
asks the portal, and it reports a cancelled dialog as `DISMISSED` *(docs, GTK 4.24.2)*. Core couldn't ask:
it never names GTK or Gio, and ruby-dbus, which it uses for Rhythmbox, can't send the open file that `OpenFile`
wants.

**To try first,** from the probe Flatpak with two mail apps installed: does `Gtk::FileLauncher`'s "Open
With" stay up, does the draft open after the pick, and is a cancel reported?

## The checks in the sandbox

The first screen and the settings window run `Setup::Checks` as they are outside it. In the sandbox
(owner, 2026-12-29):

- **The bundle's own things need no check:** `whisper-cli` and the converters, so `Setup::Whisper` and
  `Setup::Converter` go, their apt lines with them.
- **Documents in GNOME's file index** are asked for through the portal. Reading or adding a Search
  Location and `localsearch reset` are out of reach, so the user gets told where in GNOME's Settings.
- **New: Thunderbird is the default for `.eml` and `.ics`,** as the portal opens a draft in whichever
  app is. Two gaps found since: `mailto:` belongs in it, the one kind that always goes to the default,
  while a file may go to a remembered pick instead ("Which app gets it"). And the sandbox's own Gio
  doesn't know the host's defaults, so how to read them is open: `Q_draft_app`.
- **The restart is untried there:** `exe/puri` `exec`s itself for "Apply and restart".

## The bare build

`flatpak/` (2026-12-29): Ruby 4.0.10, libyaml, libshumate, ruby-gnome and Puri with its bundle, on the
GNOME runtime 51, with Wayland, the GPU, the network and the file index's policy as its only
permissions. Tried, before that policy, on Fedora 45
in a headless GNOME session: the popup opens, a typed question is answered, the map draws its tiles,
and `gapplication action … quit` ends it.

- **Size:** 21 MB, 190 MB installed, beside the runtime. Rebuilding Ruby and all
  after it takes under four minutes.
- **The build has no network,** so `flatpak/sources.rb` lists each gem with Gemfile.lock's hash, anew
  before each build.
- **The SDK has libraries that the runtime lacks:** without libyaml in the bundle Puri built and didn't
  start. `ldd` over the installed `/app` found no other.
- **GTK decodes images in a sandbox of its own,** through `flatpak-spawn --sandbox`, so that works for an
  app without any permission of its own, as the converters would need.
- Not tried: a real GPU, a real desktop session, and aarch64, for which `sources.rb` picks no gems: it
  takes x86-64's prebuilt nokogiri and sqlite3.
- Not in it: `whisper-cli`, the converters, any permission for mail, the documents folder, music or the
  mic. So Puri without `--dummy` starts, finds no config and says so.
- `dev/` is in it, for `--dummy`.
- The desktop entry, the service, the metainfo and the icon are `data/`'s, which `rake install` uses
  too. The metainfo has no `<releases>`, as Puri has no version yet: the first release needs one.

## The work beside the holes

- **Not the packaging itself:** Horda (`~/work/my/horda`) ships as a `.flatpak` on its GitHub
  releases, with `build.sh`, `flatpak/newer.py`, a CI job that tests the installed package and a
  `RELEASING.md`, all to copy.
- **Two of Horda's findings hold for Puri too:** `localhost` may not resolve in a sandbox where
  `127.0.0.1` works, and on Ubuntu 26.10's newer kernels any Flatpak can abort in `getaddrinfo`
  (Horda's `R_flatpak_localhost`, `R_flatpak_getaddrinfo`).

## Open questions

- `Q_flatpak_shortcut` (postponed, owner, 2026-12-29): two ways to compare. Puri starts at login and
  takes the shortcut itself, through the portal, which binds it to a session of a running app
  *(docs)*. Or the user binds `gapplication launch io.github.mvysny.Puri` in GNOME's Settings, by hand,
  and the first press starts Puri from cold.
- `Q_flatpak_updates`: a bundle alone, or a repo beside it?
- `Q_draft_app`: is the user's choice of app enough, or must Puri keep a draft out of one that hides a
  field? The lean: enough, and the first screen's check only advises, as the button names every
  recipient, Bcc included, before the draft leaves Puri. Stricter: the file launcher's `always_ask` shows
  the dialog each time, at one more click, but `Gtk::UriLauncher` has no such switch. Reading the host's
  `mimeapps.list` files would need a mount and still miss the portal's remembered picks.
- `Q_draft_button_everywhere`: does a checkout get the button too, or does it keep opening Thunderbird at
  once? One way is less code, and the specs then cover what users get. But outside a sandbox GTK hands
  over a plain path, and Ubuntu's Thunderbird, a snap, can't read one in a hidden folder such as
  `~/.cache`.

## Postponed: Flathub's Thunderbird

pikuri looks for Thunderbird's profile in the snap's and apt's folders only; its `Profile` calls
Flatpak out of scope. Whoever runs Thunderbird from Flathub gets no mail or calendar in Puri, Flatpak
or not, unless `profile_dir` names it. Its profile is in
`~/.var/app/org.mozilla.thunderbird/.thunderbird` *(tried)*.
