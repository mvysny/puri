# Flatpak: one file from the GitHub release, sandboxed, for every distro

**Under way: the bundle answers from a real model and reads the owner's mail** (owner, 2026-12-31: Fedora 45,
GNOME 51.2, Fedora's Thunderbird 162). `rake flatpak` makes it, `build/puri.flatpak`. Search and drafts, the two
likeliest to sink the idea, work from real sandboxes, and the manifest has the permissions for search,
mail, documents, notes, Rhythmbox, the mic and GNOME Maps: "The permissions". The shortcut works too. "Where to go
on" has the rest.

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
  In the sandbox: "The checks in the sandbox".
- **Every distro is a target, and Ubuntu is one of them,** as the bundle brings the dependencies. But
  **GNOME only, for now**: the search needs its file index, the shortcut a portal.
- **Thunderbird from the host's packages and Ubuntu's snap,** the two the bundle mounts. Flathub's is
  postponed: "Postponed: Flathub's Thunderbird".
- **The shortcut goes through the portal, and Puri starts at login** (owner, 2027-01-02): built,
  `D_shortcut_portal`.
- **Releases by hand, as Horda's** (owner, 2027-01-02): regular ones, `puri.flatpak` on GitHub's release page. Puri says
  when a newer one is out, built, `D_release_check`. The user downloads it, quits Puri and installs it. A repo that updates Puri by itself is on hold:
  `design/ideas/waiting/flatpak-repo.md`.

## Where to go on

1. The release: a `RELEASING.md` after Horda's, with `lib/puri/version.rb` and the metainfo's `<releases>` in it. The web
   page's list and drawing of what leaves the computer, and `docs/tools.html`, have to name the look for a newer
   release, which only the Flatpak does. The install guide, `bin/setup` gone, and `D_setup`
   and AGENTS.md's distro-packages convention with it. pandoc is GPL: its licence, and where its source is, have
   to come with the bundle. The guide says how to remove Puri, too: `flatpak uninstall` leaves GNOME's
   `~/.config/autostart/io.github.mvysny.Puri.desktop` *(tried)*, and without `--delete-data` Puri's own folder. `docs/tools.html` and `docs/install.html` say that office files need podman.

These work against a real model in the owner's session on Fedora (2027-01-01): mail, the calendar,
documents by their text, notes, contacts by the start of a name, the buttons of a new mail, a reply and an event,
the map and its pins, music, dictation and "Apply and restart".

## Not on Flathub

Decided (owner, 2026-12-28). Flathub's requirements, read that day: a manifest "must not contain
AI-generated or AI-assisted content", AI tools may not open or answer the submission, AI-written
code must be disclosed and may be refused for it, very young apps generally aren't accepted.
(<https://docs.flathub.org/docs/for-app-authors/requirements>) None of it binds a bundle of our own.

Two things Flathub would have given:

- **Updates.** A bare bundle never updates: "The release check". A repo of our own is on hold,
  `design/ideas/waiting/flatpak-repo.md`.
- **The runtime.** The bundle doesn't hold the GNOME runtime; `--runtime-repo` names where to get
  it *(docs)*, and that is Flathub, so the user's machine still fetches from there.

## What the sandbox buys

- Puri's own code, its gems and their native parsers can't touch `~/.ssh`, the browser's profile or
  the rest of the home.
- Today's rule that Puri writes only in `Notes/` holds in Ruby alone. Mounting the documents folder
  `:ro` and its `Notes` `:create` would have the kernel hold it too. The same for the mail:
  the Thunderbird profile `:ro`.
- It can't enforce *search, never fetch*: network access is all or nothing.

## The permissions

In the manifest, and tried on Fedora 45 (2026-12-29) from Puri's own bundle: Core without its windows, a
scripted model server, a LocalSearch of its own and the Thunderbird testbed pikuri had then.

- **The documents are read-only, and `Notes` is writable:** the kernel refuses a write beside it
  (`EROFS`). `:create` makes the folder on the first start, before Puri does.
- **A Documents folder of another name works** (`~/Dokumenty`): Flatpak writes a `user-dirs.dirs` of its
  own into the sandbox's config folder, and Puri reads that.
- **Mail, attachments' names, contacts and the calendar are read** from `~/.thunderbird`, mounted `:ro`,
  and no file there changed. A reply and an event got staged in Puri's cache. In the snap's folder the
  profile was found, by the first screen's check.
- **Search finds a document by its text, and `read` and `write` work on it.**
- **A new Thunderbird's profile** goes in `~/.config/thunderbird`, and in `~/.thunderbird` only where that
  folder exists already *(tried: Fedora's 162, headless, in an empty home)*. pikuri finds it since
  `1d28a600`. Flatpak shows the mount at `~/.config` and in the sandbox's own `XDG_CONFIG_HOME`, as two
  folders to `realpath` *(tried with another folder)*, so pikuri looks only in the second.
- **The snap's whole folder is mounted,** `~/snap/thunderbird`, as a fresh profile on Ubuntu 26.04 goes in
  `current/.config/thunderbird` *(tried, 2027-01-02, Thunderbird 162)*. `current` is a link, which moves when Thunderbird
  first starts after an update of the snap. Mounted by itself, Puri went on reading the copy from before
  the update; with the whole folder it followed.
- Not tried: a folder that isn't there yet when Puri starts, which a mount can't show until the next start.

## The holes

| Need | In the sandbox |
|---|---|
| llama-server, whisper-server | Both are the user's own, outside the bundle, reached over the network (`D_model_server`, `D_dictation_later`) |
| Office files (`D_extractors`) | Done: pandoc in an inner sandbox, "Office files in the sandbox"; PDFs through pikuri-pdf |
| Document search | TinySPARQL's portal works *(tried)*, with pikuri's queries as they are: "Search through the portal". It grants by graph, not by folder, so Puri could read the text of every document indexed, and `Roots` stays the only gate. Needs localsearch on the host |
| Documents folder | Done: `xdg-documents:ro`, `xdg-documents/Notes:create`. Another `folder` in the config needs a `flatpak override` |
| Reading Thunderbird | Done: `~/.thunderbird`, `~/.config/thunderbird` and the snap's whole folder, `:ro` |
| Files by name (`glob`) | Done: ripgrep's release binary, pinned by its hash (owner, 2026-12-29), as pikuri's agent won't start without `rg`. Building it would take Flathub's Rust extension and a hash for each crate |
| Drafts, replies, `.ics` | Done: a button, which opens the draft through the OpenURI portal: "Drafts through the portal" |
| Rhythmbox | Done: `--talk-name` for its three bus names, `play_music` unchanged: "Rhythmbox from the sandbox" |
| The weather's units (`D_weather`) | The locale's, `LC_MEASUREMENT` *(tried)*: the runtime has no `org.gnome.GWeather4`, and the settings portal doesn't show it. A choice made in GNOME Weather against the locale, °C on a US desktop, is lost |
| Mic | Done: `--socket=pulseaudio`, and `parec` in place of `pw-record`: "The mic and GNOME Maps" |
| Shortcut, autostart | Done: the GlobalShortcuts (GNOME 48 and later) and Background portals, in place of `Setup::Install`'s gsettings and files: "The shortcut" |
| GNOME Maps | Done: `--talk-name`, and the same URL as in a checkout: "The mic and GNOME Maps" |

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
- **Ubuntu 26.04's portal** (TinySPARQL 3.11.0) finds a document by its text, too *(tried, 2027-01-02)*.

## Office files in the sandbox

Built (2026-12-31): `flatpak/convert.sh` runs pandoc 3.15's release binary, pinned by its hash (owner, that day).
Why so: `D_extractors`. Tried on Ubuntu 26.04 from Puri's own bundle:

- **DOCX, XLSX, PPTX, ODT, EPUB and RTF are read,** in 0.1 to 0.2 s, what LibreOffice saved too. An old `.xls`
  and an OLE file standing for a password-protected DOCX are an "unsupported format", a CSV that a mail calls Excel
  is read as text, and for a file cut short the model gets pandoc's reason.
- **Where it stops, at 1 GB or 4 minutes:** 60,000 rows of 10 columns are read, in 15 to 19 s, and 120,000 are
  too big; 20,000 paragraphs of 40 words are read, in 10 s, and 40,000 are too big. So is a 1.5 KB sheet with one
  stray cell at CV50000. The model is told that the file is too big for Puri to read.
- **`flatpak-spawn --sandbox --no-network` shuts pandoc away:** no documents, no home, no network, no session bus,
  a `/tmp` of its own. It starts with the session's variables, tokens too; `env -i` leaves pandoc only `PATH`, and
  PID 1's `environ` is empty. The host's fonts stay in sight.
- **A `timeout` around it isn't enough:** a TERM to flatpak-spawn, as when Puri quits, leaves pandoc running, for up
  to 4 minutes and with 1.2 GB. So the time limit is inside. When Puri crashes, `--watch-bus` ends pandoc.
- **pandoc takes an XLSX cell without its `r` attribute (`r="A1"`) for empty,** so a sheet written that way looks
  empty to the model. Seen with a file made by hand; reported to nobody yet.
- **A DOCX, XLSX or PPTX is refused, its right type named or not, when 4 KB or more of other parts come first,** such
  as a thumbnail: the gem sniffs only those 4 KB. Seen with files made by hand; no program known that writes one.
- Not tried: a real attachment through the model, Fedora, and aarch64.

## Rhythmbox from the sandbox

Tried on Fedora 45 (2026-12-30) from Puri's own bundle, on a private session bus with Fedora's Rhythmbox
3.5.1, headless, and the specs' five tracks; Core without its windows, a scripted model calling `play_music`:

- **Without the names Puri takes Rhythmbox for not installed:** the bus proxy hides them, and the agent gets no
  `play_music`, with one line in the log.
- **With them it all works:** the first call starts Rhythmbox on the host, and an artist, an album, a genre and a
  song play, as they do from a checkout. The sandbox needs no Music folder, as only URIs cross.
- In the owner's desktop session it started and played (2026-12-31).
- Not tried: a library of thousands; Ubuntu's Rhythmbox; Flathub's.

## The mic and GNOME Maps

Tried on Fedora 45 (2027-01-01) from Puri's own bundle:

- **The mic goes through PulseAudio's socket,** which carries sound alone; WirePlumber lets a Flatpak on PipeWire's
  own see every node, cameras too *(its scripts)*. `pw-record` can't use it, `parec` can, and is in the runtime.
- **`parec` needs `--latency-msec=50`:** without, it passes the sound on every 2 s, so up to the last 2 s of a
  clip were lost, and the level bar stood still. With it a clip misses 0.05 s, as with `pw-record` on the host.
  Measured on a PipeWire of its own, with a tone for a mic.
- **A pin opens GNOME Maps over the session bus,** `Open` of `org.freedesktop.Application`, in a checkout too. Maps
  51 took the URL on a headless mutter. Where it isn't installed the browser gets it.
- **Not `geo:` through the portal:** it opens a nameless pin (`R_gnome_maps`), and five apps and sites take it on
  Fedora, so it would ask which.
- **In the owner's session** dictation worked with the real mic, and a pin opened its café in Maps, which came to
  the front.
- Not tried: the browser through the portal.

## The shortcut

Tried on Fedora 45 (2027-01-02) from Puri's own bundle, in a headless GNOME Shell 51.2 with the desktop's real
portals. What they answer: `R_portal_shortcut`; why so: `D_shortcut_portal`.

- **The first screen's button brings GNOME's dialog,** over Puri's window, and "Add" binds Super+Alt+Space. A press then
  opens the pill with the cursor in it.
- **A login, by the line GNOME wrote into `~/.config/autostart`:** no window and no dialog, and the key works. So it
  does after "Apply and restart", and after the keys changed while Puri ran, the old ones then dead.
- **With a broken config** a press shows the dialog that says so, and closing it ends Puri.
- **In the owner's session** (2027-01-02) the shortcut worked, and still did after a logout and a login.
- **On Ubuntu 26.04 too** (2027-01-02, GNOME 50.1, its own desktop in a VM): the dialog, the key, a reboot with automatic
  login, and the key changed on Puri's page in GNOME's Settings.
- **After "Remove All Shortcuts" on that page** the next start brings GNOME's dialog once more, as nothing tells Puri of the
  removal; Cancel ends it.
- Not tried: a GNOME older than 48.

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
snap.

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
the app shows every field it sends (pikuri's `D_thunderbird_handoff`). Puri leaves the app to the user
all the same: `D_send_in_thunderbird`.

### The button

Built (2026-12-29): the draft waits under the answer as a button, and Desktop opens it on the click, in a
checkout too. Why, and why not at once: `D_send_in_thunderbird`. How: `Core::Outbox`,
`Desktop::HandoffRow`, `Desktop::DraftLauncher`.

Tried with `puri --dummy` from the bundle, in a headless GNOME Shell 51 on Fedora 45, with Thunderbird
162 from the host's packages, GNOME Calendar and a made-up second mail app:

- **The "Open With" dialog stays,** 30 seconds at least, on top of Puri's window, which it blocks. The
  draft opens after the pick, and Cancel leaves the button as it was.
- An event opened in Thunderbird's import wizard, with GNOME Calendar preselected in the dialog. A new
  mail opened with no dialog.
- **A reply opened from the right identity, its name filled in,** though its file has the address alone.
- **In the owner's session on Fedora** (2027-01-01) a reply opened in Thunderbird with no dialog, from the account the
  mail came to and to its `Reply-To`, as Thunderbird is the only app recommended for `.eml` there. An event asked
  "Open With", as GNOME Calendar takes `.ics` too and is the default.
- **With no portal running GTK never answers the click,** so the user sees nothing happen. Seen in a
  session that lacked `graphical-session.target`, which a real one has.

- **With Ubuntu's snap** (2027-01-02, `puri --dummy` from the bundle in Ubuntu's own desktop) a new mail, a reply and an
  event opened, with no dialog, and the portal started Thunderbird. GNOME Calendar wasn't installed.

Not tried: a checkout on Ubuntu.

## The checks in the sandbox

The first screen and the settings window run `Setup::Checks` as they are outside it. In the sandbox
(owner, 2026-12-29):

- **The bundle's own things need no check:** the converter, so `Setup::Converter` is skipped there, and goes with
  `bin/setup`.
- **Documents in GNOME's file index:** done, asked for through the portal. Reading or adding a Search
  Location, whether the index is idle and `localsearch reset` are out of reach, so the user gets told
  where in GNOME's Settings.
- **No check that Thunderbird is the default** for `.eml`, `.ics` and `mailto:` (owner, 2027-01-02):
  `D_send_in_thunderbird`.
- **No mail account found** *(2027-01-02, a spec only)*: the advice says to quit Puri and open it again, as a mount
  shows a folder only if it was there at the start, and that Flathub's Thunderbird isn't read. "Apply and restart"
  wouldn't do, as its `exec` stays in the same sandbox.
- **The restart works there,** from the first screen: `exe/puri` `exec`s itself for "Apply and restart", and a
  changed server address, model and Brave key all held after it *(tried, owner, 2026-12-31)*.

## The bare build

`flatpak/` (2026-12-29): Ruby 4.0.10, libyaml, libshumate, ruby-gnome and Puri with its bundle, on the
GNOME runtime 51, with Wayland, the GPU, the network, the file index's policy and five folders as its
only permissions. Tried, before the policy and the folders, on Fedora 45 in a headless GNOME session:
the popup opens, a typed question is answered, the map draws its tiles, and `gapplication action … quit`
ends it.

- **Size:** 44 MB, 286 MB installed, beside the runtime, more than half of it pandoc. Rebuilding Ruby and all
  after it takes under four minutes.
- **The build has no network,** so `flatpak/sources.rb` lists each gem with Gemfile.lock's hash, anew
  before each build.
- **The SDK has libraries that the runtime lacks:** without libyaml in the bundle Puri built and didn't
  start. `ldd` over the installed `/app` found no other.
- **GTK decodes images in a sandbox of its own,** through `flatpak-spawn --sandbox`, so that works for an
  app without any permission of its own.
- Not tried: a real GPU, and aarch64, for which `sources.rb` picks no gems: it
  takes x86-64's prebuilt nokogiri and sqlite3.
- Puri without `--dummy` starts and writes its config, and its agent answers *(tried, with a real model)*.
- `dev/` is in it, for `--dummy`.
- The desktop entry, the service, the metainfo and the icon are `data/`'s, which `rake install` uses
  too. The metainfo has no `<releases>`, as Puri has no version yet: the first release needs one.

## The smoke test

CI's `check-flatpak` builds the bundle on each push, installs it and runs `rake flatpak:smoke`: on a headless
mutter, a typed question goes to a made-up model server, its answer is saved, Ctrl+Q ends Puri, and
`puri-convert` reads a DOCX in its inner sandbox. It fails without the network and without Wayland *(tried,
2026-12-31)*.

- **Only `build/repo`, not the packed file:** packing takes 1:47 on one core (2026-12-31), so the release has to
  try the file itself.
- **What it can't show:** the GPU, the desktop's portals, Thunderbird, the file index, Rhythmbox, the mic,
  GNOME Maps.
- **Not run on the bundle's libraries: the specs.** Horda runs its own so (`tests/in-flatpak`). Core's on Ruby 4.0
  would be the cheap part.

## The work beside the holes

- **Not the packaging itself:** Horda (`~/work/my/horda`) ships as a `.flatpak` on its GitHub
  releases, with `build.sh`, `flatpak/newer.py` and a `RELEASING.md` to copy. Its CI job is copied.
- **Two of Horda's findings hold for Puri too:** `localhost` may not resolve in a sandbox where
  `127.0.0.1` works, and on Ubuntu 26.10's newer kernels any Flatpak can abort in `getaddrinfo`
  (Horda's `R_flatpak_localhost`, `R_flatpak_getaddrinfo`).

## The release check

Built (2027-01-02), `D_release_check`: `Setup::Releases` and the popup's `ReleaseNotice`. From inside the
built bundle it asked the real GitHub that day, and found Horda's 0.2 for a 0.1, and nothing for Puri, which has no release yet.

- **A start without the network,** as at a login before the Wi-Fi is up, asks again only after an hour.
- Not tried: the installed bundle's own start with it, and the page's button through the portal.

## Postponed: Flathub's Thunderbird

Its profile is in `~/.var/app/org.mozilla.thunderbird/.thunderbird` *(tried)*, and thunderbird_desktop
finds it there since `2539c96`, so a checkout of Puri reads it. The bundle doesn't mount that folder, so
in the Flatpak whoever runs Thunderbird from Flathub gets no mail or calendar. What is left is a `:ro`
mount for it, and for the ESR's `org.mozilla.thunderbird_esr`, and trying it.
