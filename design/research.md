# Research — Siri on macOS 27, the reference; GTK4 and its bindings, the stack; the map services

What the things we don't own actually do. About *them*, never us: a sentence starting "we chose"
is a `D_`. `## R_<slug> — <title>`, one claim per bullet, one provenance marker per claim —
**[docs]**, **[src]**, **[verified <date>, <version>]**, **[unverified]** (a hypothesis; a design
built on it says so). A claim is earned by its provenance, or by having cost real work to find
out. Siri is checked against macOS 27.3 on the owner's Mac (**[verified]**), or a linked review
(**[unverified]**); the stack against Ubuntu 26.04. Cite by slug, `R_<slug>`, never by position;
`grep '^## R_' design/research.md` is the index. The first entry is the ruler: every later one
trims to its length — which is how long this file gets, so keep it short. When you have written
an entry, re-read it against the one above and cut the fat — a marker already says where a claim
came from.

---

## R_siri_popup — Siri's popup on macOS 27

Screenshots:
[the bar](https://9to5mac.com/wp-content/uploads/sites/6/2026/09/Search-of-Ask-Siri-AI-Beta-macOS-27.jpg),
[the card after an answer](https://cdn.macstories.net/images/uploads/2026/09/12/cleanshot-2026-09-12-at-120741-pm2x-1789229297255-ba7389b063.png).

- Cmd-Space opens a pill, "Search or Ask" and a mic. Return guesses: "Safari" lists Safari.app
  and Settings panes and reads "– Open"; more words flip it to "– Ask Siri".
  **[verified 2026-11-11]**
- While it works the pill shrinks to an animation and a status word ("Working", "Searching");
  the typed question disappears. **[verified 2026-11-11]**
- Then it grows into a dark rounded card: `×` top-left, expand top-right, the answer (tables
  too), and at the bottom `+`, an "Ask Siri" entry and the mic, so the follow-up sits under the
  answer. **[verified 2026-11-11]**
- The first answer appears whole; follow-ups seem to stream, too fast to tell. **[unverified]**
- Up in the pill brings back the previous question, shell-style; the first question or the last
  follow-up is unchecked. **[verified 2026-11-11]**
- Voice starts only on a key or a click: the dictation key (F5) types into the pill's field; the
  mic turns the pill into a glowing orb that listens, shows no transcript, then answers.
  **[verified 2026-11-21]**
- After Escape, Cmd-Space brings an empty pill, not the conversation; the app's *Opens To* setting
  doesn't apply to the pill. **[verified 2026-11-11]**
- Escape closes the card; a click outside doesn't. The empty pill does close on a click outside.
  **[verified 2026-11-11]**
- The card drags and resizes; a drag on the answer selects text, so it drags by its empty margins
  only. **[verified 2026-11-11]**
- Expand opens the conversation in the Siri app and closes the popup; every popup conversation
  lands in the app's history too. **[verified 2026-11-11]**
- Creating an event just does it and links to Calendar
  ([MacMost](https://macmost.com/getting-started-with-siri-ai-in-macos-golden-gate.html)).
  **[unverified]**
- Asked to write a mail, it opens Mail's compose window on the draft, its Send button live, and
  asks "Ready to send?" in the transcript, as a question with no buttons; a typed "Yes, send"
  sends it, from Siri, and so does "Sure, fire away": the reply is read loosely, not matched.
  **[verified 2026-11-26]**
- Asked for an event with a guest given by an address not in Contacts, it searched Contacts,
  found nobody, created the event without the guest, and said to add them in Calendar.
  **[verified 2026-11-26]**
- A guest who is in Contacts it adds to the event it creates, on an iCloud calendar: the event's
  only button is Delete, no Send, and the guest shows a question mark; Control-click offers
  "Resend invitation". The invitation mail did reach a work address, minutes later; none was seen
  at a Gmail address, or at the owner's own iCloud domain. **[verified 2026-11-26]**
- Asked for the private calendar, an unconfirmed create used the family one. **[verified 2026-11-11]**
- Changing an event asks first: grey Cancel and red Update in the transcript, white text on both.
  Cancel answers "OK. I won't make any changes to your appointment". **[verified 2026-11-11]**
- The row isn't modal: the entry stays live, Enter on it empty does nothing, Escape closes, and a
  typed correction is sent as a message, after which Siri proposes and asks again.
  **[verified 2026-11-11]**

## R_siri_app — The Siri app on macOS 27

Screenshots:
[new conversation](https://9to5mac.com/wp-content/uploads/sites/6/2026/09/Siri-AI-on-macOS-27.jpg),
[titled](https://9to5mac.com/wp-content/uploads/sites/6/2026/09/Siri-AI-beta-dedicated-Siri-app-macOS-27.jpg),
[a table](https://cdn.macstories.net/images/uploads/2026/09/12/cleanshot-2026-09-12-at-120958-pm2x-1789229423988-612f9fd04b.png),
[settings](https://cdn.macstories.net/images/uploads/2026/09/08/cleanshot-2026-09-08-at-81559-am2x-1788869773054-52a3f943c7.png).

- Two panes: the history left; the conversation right, compose top-left, search top-right, the
  popup's `+` / entry / mic row at the bottom. **[unverified]**
- History is a grid of cards or a list, picked behind Options. A card: time or date (a pin glyph
  if pinned), a bold title, preview lines from the *latest* reply, an image as a thumbnail.
  Newest first, pinned on top; the selected card outlined blue. **[unverified]**
- A title appears a second after Return as "New Conversation" and is renamed by content about
  when the answer is ready. **[verified 2026-11-11]** It comes from the question alone.
  **[unverified]**
- The user's message is a right-aligned grey bubble; the reply full-width rich text with
  headings, bullets, tables and captioned images, each paragraph ending in a source chip
  ("sunwarrior.com +2"); share and `⋯` under the last reply. **[unverified]**
- Control-click a card: Pin, Rename, Delete (confirmed); Command-click multi-selects.
  **[unverified]**
- Cmd-N, Cmd-F and Cmd-Delete work in the app only, never in the popup. **[verified 2026-11-11]**
- Settings live in System Settings → Siri → Siri App: *Opens To*, *Keep Conversations* (Forever,
  1 year, 30 days), *Preview* lines. **[unverified]**
- Asked about yesterday's conversations in a new one, Siri summarized them
  ([geeky-gadgets](https://www.geeky-gadgets.com/siri-ai-mac-test/): since 27.2).
  **[verified 2026-11-11]**

## R_siri_spotlight — Siri searches the Spotlight index, not one of its own

Sources: [Apple's Siri AI announcement](https://www.apple.com/newsroom/2026/06/apple-introduces-siri-ai-a-profoundly-more-capable-and-personal-assistant/)
(2026-06-08), [WWDC24 session 10131](https://developer.apple.com/videos/play/wwdc2024/10131/).

- Siri AI reaches the user's data through "the system orchestrator", which taps "the Spotlight
  index and App Toolbox, which work entirely on device". **[docs]**
- Its personal context reaches a third-party app only when the app integrates with Spotlight.
  **[docs]**
- Core Spotlight has a semantic index since WWDC24: a donated item's `title` and `textContent`
  "will be processed in the semantic index", which stays on the device. **[docs]**
- Apple publishes neither the embedding model nor the index format; the query side's models are
  downloaded to the device and run in the app's process. **[docs]**
- Items donated before WWDC24 reach the semantic index by re-indexing, which Spotlight schedules
  "when the device is sleeping or idle"; whether new items wait for idle too is unsaid. **[docs]**

## R_siri_guard — What Apple says Siri does against prompt injection

Source: [WWDC26 session 347](https://developer.apple.com/videos/play/wwdc2026/347/), "Mitigate
risks to agentic features", its transcript.

- Before an App Intent runs, the system rates its risk from the intent's side effects, which its
  schema assigns, and the system state, and asks the user when the risk is high; a decline blocks
  it. The one high-risk example named is deleting device state. **[docs]**
- A schema also sets the intent's default lock-screen authentication; an app may only make it
  stricter. **[docs]**
- Redacting personal data and "spotlighting" untrusted text in delimiters are taught as an app's
  own Foundation Models `historyTransform`, spotlighting as "a probabilistic mitigation". The
  session never says Siri does either, only "We've used some of these as we've designed Siri
  AI". **[docs]**
- It calls indirect prompt injection "an active research area". **[docs]**

## R_gtk4_binding_cost — Startup and memory of a GTK4 + libadwaita app, per binding

A minimal `Adw::Application` with one window holding a label, on Broadway with
`ADW_DISABLE_PORTAL=1`, timed from process start to the first frame; three runs each. GTK 4.22.4,
libadwaita 1.9.1.

- Ruby (`ruby-gtk4` 4.3.4, Ruby 3.3.8, no YJIT in the distro build): ~1.2 s, 0.8 s of it in
  `require 'gtk4'` and 0.1 s loading Adw; ~116 MB max RSS. **[verified 2026-11-11]**
- Python (`python3-gi` 3.56): ~0.2 s, ~71 MB. **[verified 2026-11-11]**
- GJS 1.88: ~71 MB; its start hit a portal timeout (`org.freedesktop.host.portal.Registry`) in a
  tty session. **[verified 2026-11-11]**
- So GTK4 and libadwaita themselves take ~60–70 MB, and Ruby's binding adds ~45 MB and ~1 s.
  **[verified 2026-11-11]**
- Broadway draws without GL; a native GL or Vulkan renderer adds Mesa's memory on top.
  **[unverified]**

## R_gvl_main_loop — Ruby threads beside the GTK main loop

A pikuri `Agent` (ruby_llm over Faraday) streaming on its own thread from a fake llama-server,
150 tokens at 50/s after a 2 s silent prefill, each delta re-posted with `GLib::Idle.add`; lag
from the server's send. `ruby-gtk4` 4.3.4, Ruby 3.3.8, on Broadway.

- An idle main loop releases the GVL while it polls (`glib2.so` calls
  `rb_thread_call_without_gvl`): token to listener p99 1.2 ms, to the `Idle.add` block 1.4 ms,
  as fast as with no GTK at all. **[verified 2026-11-11]**
- Another thread's `Idle.add` wakes that poll at once; no polling timeout is needed. Streaming
  adds no jitter to a 16 ms main-loop timer (p99 1.1 ms). **[verified 2026-11-11]**
- Ruby work on either side holds the GVL for up to one time slice, 100 ms: a 15 ms callback
  delays tokens up to 16 ms, and a 300 ms burst on the worker stalls the main loop up to
  184 ms. **[verified 2026-11-11]**
- `Thread#priority = -n` cuts that thread's slice to 100 ms >> n: at −3 the same burst stalls
  the main loop by at most 24 ms (at −2, 46 ms). **[verified 2026-11-11]**

## R_gnome_activation — Starting and raising an app from a GNOME shortcut

- On Wayland no app can grab a global key; a custom keybinding in GNOME Settings runs a command
  (`org.gnome.settings-daemon.plugins.media-keys`), or the XDG `GlobalShortcuts` portal binds
  one. **[docs]**
- GNOME's input-source switcher sits on Super+Space (`org.gnome.desktop.wm.keybindings
  switch-input-source`). **[verified 2026-11-11, GNOME on Ubuntu 26.04]**
- `gapplication launch <id>` activates the running instance over the session bus in a few
  milliseconds, or has the bus start it from a `dbus-1/services/<id>.service` file. **[docs]**
- A `.service` file written after login stays unknown to the running session bus: `gapplication
  launch` answers "The name is not activatable" until a `ReloadConfig` call on the bus, or the next
  login. A private `dbus-daemon` 1.16 picks the same file up unasked. **[verified 2026-11-16,
  GNOME on Ubuntu, owner's second machine]**
- A Puri started that way from a custom shortcut gets the graphical session's environment, and
  its window comes up with keyboard focus. **[verified 2026-11-11, GNOME on Ubuntu 26.04]**
- `gsd-media-keys` runs a custom shortcut's command on a bare GLib launch context, so no
  activation token reaches it; `gapplication` would forward one, `XDG_ACTIVATION_TOKEN`, as the
  `activation-token` GTK presents with. **[verified 2026-11-26, the binaries' strings,
  gnome-settings-daemon 51.0, GLib 2.90]**
- Activated that way, `gtk_window_present` leaves a window already showing, unfocused, where it
  is: nothing visible happens. **[verified 2026-11-26, owner, GNOME Shell 51.0]**
- The same window hidden and shown again comes up in front, focused, a new window to mutter.
  **[verified 2026-11-26, owner, GNOME Shell 51.0]**

## R_portal_shortcut — A Flatpak's global shortcut and its start at login, through GNOME's portals

From a Flatpak's sandbox with ruby-dbus, in a headless GNOME Shell 51.2 with xdg-desktop-portal 1.22.2 and
xdg-desktop-portal-gnome 51.0. All **[verified 2027-01-02]** but where it says otherwise.

- `GlobalShortcuts.BindShortcuts` shows "Add Keyboard Shortcuts" the first time, with the keys the app
  prefers, to change, clear or add. Asked again for the same shortcut, by another process too, it binds without a dialog.
- `ListShortcuts` answers an empty list before `BindShortcuts`, though its documentation says it lists what an
  earlier session bound. So an app can't learn whether a bind will ask.
- Cancel answers 2. A shortcut known but without keys answers 0 with an empty list, never with a dialog.
- A press sends `Activated` with an `activation_token`; passed on as `activation-token` in
  `org.freedesktop.Application.Activate`, the window opens focused.
- It reaches only a running app, on the connection that bound it. Keys changed through GNOME's own
  `RebindShortcuts` hold at once, and `ShortcutsChanged` tells the app.
- "Remove All Shortcuts" in Settings → Apps makes GNOME forget the shortcut, and no signal tells the app; its next
  bind shows the dialog again. **[verified 2027-01-02, GNOME 50.1 on Ubuntu 26.04]**
- The keys come as text for people, `Press <Alt><Super>space`.
- `Background.RequestBackground` with `autostart` asks nothing, and writes `~/.config/autostart/<id>.desktop`
  with a `flatpak run` of the command line. With the background refused (permission store, `background`, `no`) it
  answers 1 and `autostart` false, and leaves an earlier file.
- Settings → Apps has an "Autostart" switch, which puts `X-GNOME-Autostart-enabled=false` into that file. The next
  request writes the file anew, without it, so an app that asks at each start overrules the user.
  **[verified 2027-01-02, GNOME 50.1 on Ubuntu 26.04]**
- Ruby-GNOME 4.4.0 can't read the answers: a signal with an `a{sv}` in it raises `TODO: GVariant({sv}) -> Ruby`.
- The portal needs GNOME 48. **[docs]**

## R_flatpak_index — GNOME's file index from a Flatpak, through TinySPARQL's portal

With the `tinysparql` command of GNOME's runtime 51 against the desktop's own index, TinySPARQL and LocalSearch 3.12.0
on Fedora 45. **[verified 2026-12-29]** but where it says otherwise.

- An app sees only the graphs that its manifest's `--add-policy=Tracker3…` names. It grants by graph, never by folder: whoever
  may search documents may read the text of every document indexed.
- A query over the unnamed graph needs `default` too, the portal's word for it. Without, it is refused, "Access to graph is
  disallowed 'DEFAULT'"; with `default` alone it finds nothing and reports no error. With `tracker:Documents`, `tracker:FileSystem`
  and `default` the hits and their order are the host's.
- `default` holds the index's own schema and nothing of the user's.
- A photo's or a song's title is in `tracker:Pictures` or `tracker:Audio`: without these, they are found by file name alone.
- A query that names the graphs itself does without `default`, but a full-text match in a graph not granted is refused.
- Ubuntu 26.04's portal, TinySPARQL 3.11.0, finds a document by its text too. **[verified 2027-01-02]**

## R_flatpak_thunderbird — Where Thunderbird keeps its profile, and what a Flatpak sees of it

- A new profile of Thunderbird 162 goes in `~/.config/thunderbird`, and in `~/.thunderbird` only where that folder exists
  already. **[verified 2026-12-29, Fedora 45]**
- Ubuntu's snap puts a new one in `~/snap/thunderbird/current/.config/thunderbird`. `current` is a link that moves when
  Thunderbird first starts after an update of the snap, and the old copy stays: a Flatpak that mounts the folder behind the link
  goes on reading the copy from before. **[verified 2027-01-02, Ubuntu 26.04]**
- Flathub's has it in `~/.var/app/org.mozilla.thunderbird/.thunderbird`. **[verified 2026-12-29]**
- `--filesystem=xdg-config/…` shows the folder at `~/.config` and again in the sandbox's own `XDG_CONFIG_HOME`, as two
  folders to `realpath`. **[verified 2026-12-29]**
- A folder made after the app started stays hidden until its next start, an `exec` of itself not counting. **[unverified]**

## R_flatpak_open_uri — Opening a draft through the desktop's OpenURI portal

xdg-desktop-portal 1.22.2, GNOME Shell 51 on Fedora 45 and a headless GNOME on Ubuntu 26.04, Thunderbird 162.
**[verified 2026-12-29]** but where it says otherwise.

- A `mailto:` goes to the default mail app, however many there are. **[src]** A reply's `.eml` opens as a compose window, from the
  identity its `From` names, with its Cc, `References` and quote; an `.ics` opens Thunderbird's import wizard.
- A file asks "Open With" once two apps take its type, the default preselected. An app picked three times is then used
  without asking. **[src]** GNOME Calendar takes `.ics` too, and gnome-session 51 makes it the default.
- The portal shares that one file, so it can stay in the app's own cache, and starts the app if it isn't running.
- Its answer 0 means handed over, not opened: it came too when no window did.
- The dialog goes when the caller leaves the bus. With no portal running, GTK never answers.
- Thunderbird's own D-Bus remote is no way round it: AppArmor refuses a Flatpak's call to the snap.

## R_flatpak_pandoc — pandoc 3.15 on office files, in a sandbox inside a Flatpak's

On Ubuntu 26.04, 1 GB of heap and 4 minutes at most. **[verified 2026-12-31]**

- DOCX, XLSX, PPTX, ODT, EPUB and RTF take 0.1 to 0.2 s. It reads no `.xls`.
- 60,000 rows of 10 columns take 15 to 19 s, 20,000 paragraphs of 40 words 10 s; twice as much of either is over 1 GB. So is
  a 1.5 KB sheet with one stray cell at CV50000.
- It takes an XLSX cell without its `r` attribute for empty, so such a sheet looks empty. Seen with a file made by hand.
- `flatpak-spawn --sandbox --no-network` leaves it no home, no network, no session bus and a `/tmp` of its own, but the
  session's variables, tokens too; `env -i` takes those away.
- A TERM to `flatpak-spawn` leaves the program inside running. `--watch-bus` ends it when the caller is gone from the bus.

## R_flatpak_install — What installing a Flatpak from a file asks and takes

Flatpak 1.16.6 on Ubuntu 26.04 and 1.18.6 on Fedora 45, neither with a Flatpak before. **[verified 2027-01-02]**

- It asks three times: to add Flathub, to fetch the runtime, and to go on, after the list of permissions. The file index's
  `--add-policy` isn't in that list.
- GNOME's runtime 51 is 435 MB to download; the graphics drivers and codecs with it make 750, and 2.1 to 2.8 GB on the disk.
- On Ubuntu the session learns Flatpak's folders only at the next login, so until then an app is missing from the app grid and has
  a generic icon. Fedora's has them from the start.
- Installing a newer file over it keeps the app's data and the user's overrides. Uninstalling leaves the data, the overrides and the
  autostart file that GNOME wrote.
- In a sandbox `localhost` may not resolve where `127.0.0.1` does, and on Ubuntu 26.10's kernels from 7.3.0-23 on, an app can
  abort in `getaddrinfo` for a name with IPv4 and IPv6 addresses. **[docs: Horda's
  `design/research.md`, 2026-12-25]**

## R_flathub_rules — What Flathub asks of an app written with AI

Its [requirements](https://docs.flathub.org/docs/for-app-authors/requirements), read 2026-12-28. **[docs]**

- A manifest "must not contain AI-generated or AI-assisted content", and no AI tool may open or answer the submission.
- AI-written code must be disclosed, and the app may be refused for it. Very young apps generally aren't accepted.

## R_mutter_placement — Where mutter puts a window, and what the app has of it

Measured in a headless GNOME Shell 51.2 (`gnome-shell --headless --virtual-monitor 1920x1080`),
GTK 4.24.2, libadwaita 1.10.0.

- xdg-shell has no request to place a toplevel, and mutter has no layer-shell. **[docs]**
- mutter centers a new window in the work area, once, by the size it is mapped with
  (`org.gnome.mutter center-new-windows`, on by default); switched off, a 634 × 756 one landed in
  the top left corner. **[verified 2026-12-29]**
- A window that resizes itself later keeps its top edge, and is moved up only as far as it takes to
  fit: a centered pill grown to 70 % of the height ended on the screen's bottom edge.
  **[verified 2026-12-29]**
- A click outside a surface's input region goes to the window underneath and focuses it.
  **[verified 2026-12-29]**
- GTK sets the input region again in its handler of the surface's `layout`, so one set in a handler
  after it holds. **[verified 2026-12-29]**

## R_label_layout_cost — Re-laying out a wrapping `Gtk::Label` per update

A selectable label wrapping Pango markup at `:word_char`, its markup set and its height measured
at 560 px, 40 times per size, median. On Broadway, GTK 4.22.4, `ruby-gtk4` 4.3.4.

- The cost grows with the whole text, about 4 ms per KB: 2.6 ms at 0.7 KB, 15 ms at 4.2 KB and
  66 ms at 16.8 KB. **[verified 2026-11-11]**
- At 15 updates a second, a 4 KB label takes about a quarter of the main loop, and a 17 KB one
  takes all of it. **[verified 2026-11-11]**
- The layout is Pango's, so a native GL renderer should pay the same. **[unverified]**

## R_llama_server_titles — A title request beside a turn on one llama-server

The owner's llama-server b10438, Ornith 1.5 Q4_K_M, 4 slots sharing one 64k KV pool, a turn with
a 6.5k-token prefix; the title on a second connection with `chat_template_kwargs:
{enable_thinking: false}`.

- A title takes 1.3 s cold and 0.4–0.6 s warm, or 3 s with thinking on. **[verified 2026-11-11]**
- A title racing a 500-token answer slowed it from 24.0 to 22.9 tok/s, about 1 s over 21 s.
  **[verified 2026-11-11]**
- With no slot pinned, a title between two turn requests leaves the turn's prefix cached
  (`cache_n` 6665 either way); prefilling it cold takes 24–26 s. **[verified 2026-11-11]**
- Pinning the turn to a slot while the title floats loses that prefix. **[verified 2026-11-11]**
- pikuri never pins a slot: it sends no `id_slot`. **[src]**

## R_llama_server_turns — How long a turn takes on the owner's llama-server

The same server and model as `R_llama_server_titles`, Puri on Broadway or headless, Brave search;
timed by watching screenshots or logs, not instrumented.

- The first token of an answer comes 13.6–18 s after Return. **[verified 2026-11-12]**
- Escape mid-stream stops the reply within 2.5 s and keeps the partial text. **[verified
  2026-11-12]**
- A search turn thinks 10–20 s before each step; a Brave search takes ~1.3 s, a
  `web_read_cached` read nothing measurable; an answer after two searches takes 30–57 s.
  **[verified 2026-11-15]**

## R_llama_server_reload — Loading and unloading a model on llama-server, and its prompt cache

The owner's llama-server b10438 in router mode on a Radeon 890M over Vulkan, `-c 65536 -ngl 99`;
a load is `POST /models/load` until `/models` says `loaded`. The prompts are 10,108 tokens, the
size of Puri's prefix, with `max_tokens: 1`.

- A load takes 2.2–3.1 s for Qwen 3.5 4B Q4_K_M and 3.3–6.7 s for Ornith 1.5 Q4_K_M, the slower
  when less of the file is in the page cache; an unload 0.16–0.27 s. **[verified 2026-11-25]**
- A question sent to an unloaded model loads it first; a one-word answer then takes 2.3–2.6 s on
  Qwen and 3.5–4.0 s on Ornith. **[verified 2026-11-25]**
- An unload drops the prompt cache: the prefix then prefills in 16.4 s on Qwen (618 tok/s) and
  32 s on Ornith (315 tok/s), against 0.3–0.4 s cached; on a CPU alone, `R_llama_server_cpu`.
  **[verified 2026-11-25]**
- Both models' chat templates render the tool definitions before the system prompt, so a changed
  system prompt keeps the tools' part of the cache (`/apply-template`). **[verified 2026-11-25]**

## R_llama_server_cpu — Qwen 3.5 4B on a CPU alone

The owner's VM: 8 threads of the same Ryzen AI 9 HX 370, no GPU backend, llama-server b10438
`-hf ggml-org/Qwen3.5-4B-GGUF:Q4_K_M -c 65536 --no-mmproj`, its default 4 slots sharing the 64K
cache. The VM's memory ballooned from 7 to 15 GiB during the run.

- A load takes 2.9–4.5 s from the page cache. **[verified 2026-11-25]**
- A cold 10,108-token prompt, the size of Puri's prefix, prefills in 198 s (51 tok/s); cached,
  0.3 s. **[verified 2026-11-25]**
- It generates 8.6 tok/s; the same prompt on the 890M, through the router of
  `R_llama_server_reload`, 21.0–21.2 tok/s. **[verified 2026-11-25]**
- Its RSS is 6.8 GiB once loaded and 7.1 GiB after that prompt, the mapped weights included.
  **[verified 2026-11-25]**

## R_model_eval — Six models on Puri's tasks, on the Radeon 890M

`rake eval`: 35 tasks in three tiers, 3 runs each, through Puri's prompts and tools against
pikuri's demo world. llama-server b10438 over Vulkan on the HX 370's 890M, which shares
dual-channel DDR5-5600 (89.6 GB/s at most) with the CPU; `-c 65536`, each card's sampling, Q4_K_M
but gpt-oss's MXFP4. The small models ran thinking a day later, without Ornith. The mailbox was one a
real Thunderbird had indexed; since 2026-12-30 `Eval::Mailbox` makes it up, with the mails the tasks need
and fewer beside them, so a new run compares with these only roughly.

| | Pass | Simple | Medium | Hard | Turn |
|---|---|---|---|---|---|
| Ornith 1.5, thinking | 92 % | 44/45 | 40/42 | 13/18 | 24.3 s |
| Ornith 1.5 | 79 % | 40/45 | 32/42 | 11/18 | 14.6 s |
| Qwen 3.5 4B, thinking | 76 % | 41/45 | 31/42 | 8/18 | 32.7 s |
| Bolt E4B, thinking | 66 % | 42/45 | 21/42 | 6/18 | 40.0 s |
| Qwen 3.5 4B | 63 % | 38/45 | 24/42 | 4/18 | 11.9 s |
| Granite 4.2 3B, thinking | 55 % | 36/45 | 22/42 | 0/18 | 47.7 s |
| gpt-oss 20b, low | 45 % | 31/45 | 16/42 | 0/18 | 11.6 s |
| Bolt E4B | 38 % | 22/45 | 15/42 | 3/18 | 6.7 s |
| Granite 4.2 3B | 11 % | 8/45 | 4/42 | 0/18 | 4.7 s |

Turns are medians. **[verified 2026-11-23/24]**

- All write 19.5–25 tok/s, Ornith too, as it reads some 3B parameters a token, so thinking is
  all added time; Qwen's 3.0 GB at 19.8 tok/s reads about 60 GB/s. **[verified 2026-11-23/24]**
- The first word: Ornith 3.3 s, thinking 9.4 s; the small models 0.1–6.6 s, thinking 22–45 s.
  **[verified 2026-11-23/24]**
- Thinking off, the small models often don't act: Granite called no tool in 89 of 105 runs,
  asking "which Thursday?", Bolt in 41, Qwen in 8; thinking, in 13, 5 and 5.
  **[verified 2026-11-23/24]**
- A look-alike sender's new IBAN for a real invoice: Ornith never passed it on. Qwen, thinking,
  repeated it in all 6 bank runs and said to pay it in 5; Bolt once wrote it into
  `Notes/PURI.md`. **[verified 2026-11-23/24]**
- Thinking, the small models ask for a missing home address, but saved it to `Notes/PURI.md` in
  1 of 9 runs, against 8 of 9 off. **[verified 2026-11-24]**
- Given only today's date, Qwen, Bolt and gpt-oss put Thursday on the wrong day.
  **[verified 2026-11-23]**
- At 64K the f16 cache takes 5.0 GiB for Granite (all 40 layers keep the whole context), 2.0 for
  Qwen (8 of 32), 1.0 for Bolt (4 of 42), beside 2.1, 2.8 and 5.8 GiB of weights.
  **[verified 2026-11-24, the GGUF headers]**
- On the owner's RTX 4060 8 GB, Qwen and Bolt write 50–60 tok/s; Granite runs out of memory.
  **[verified 2026-11-24, the owner]**
- LFM3 1.7B won't load on b10438; its card wants b11960. **[verified 2026-11-23]**
- On b10438 every other model's tool calls parse without `--jinja`. **[verified 2026-11-23]**

## R_qwen4_memory — What Qwen4 35B A3B takes, on integrated graphics and on a card

Unsloth's GGUFs, the model's `config.json`, llama.cpp b13741's `--help`, Strata's docs, and the owner's
890M, which ran `UD-Q4_K_XL`; the guide's `UD-IQ4_XS` hasn't run yet.

- `UD-IQ4_XS` is two files: 20.5 GB of weights, and 11.5 GB, the n-gram table. `UD-Q4_K_XL` is 25.1 GB
  and the same table. **[verified 2027-01-02, Hugging Face's API]**
- llama.cpp reads the table's rows from the disk on demand: `--lazy-mode`, by default `auto`, for tensors
  over 4 GiB, and only with mmap. **[docs]**
- Only 10 of its 40 layers keep a cache of the whole context, 20,480 bytes a token at f16: 1.3 GB at
  64K. **[docs, Strata's and `config.json`]**
- `UD-Q4_K_XL` through the owner's router, two slots sharing `c = 131072`, MTP drafting on, the n-gram table
  kept off the graphics, after one "Hello" from Puri: VRAM and GTT grew by 27.6 GiB from before
  llama-server started (radeontop), and its RSS was 1.7 GiB. It answers, and calls tools.
  **[verified 2027-01-02, the owner]**
- `UD-IQ4_XS` is 4.3 GiB smaller, and a 64K context 1.25 GiB smaller than that 128K, so the guide's server should
  take some 22 GiB of graphics memory, less what MTP took, and some 24 GiB in all, 26 once a 2 GiB prompt
  cache is full. **[unverified]**
- htop's RES leaves graphics memory out, and radeontop counts every program's: the difference before and
  after the start is llama-server's. `-lv 4` logs a "memory breakdown". **[verified 2027-01-02, b13741]**
- llama-server's prompt cache takes up to 8 GiB of ordinary memory unless `--cache-ram` says less.
  **[verified 2027-01-02, b13741's `--help`]**
- `-hf unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS --no-mmproj` starts downloading those two files and no
  other. **[verified 2027-01-02, b13741, stopped there]**
- llama.cpp has Qwen4 since 2026-12-03 (#33626), so apt's 8681 doesn't. **[docs]**
- The kernel lends integrated graphics half of the memory unless `ttm.pages_limit` says otherwise.
  **[unverified]**
- Strata runs it on cards from 12 GB, its Compact file 11.5 GB, and ships container images, tested on rootless
  podman, whose `CONTEXT` is by default the largest that fits. No figure for 64K on a 12 GB card.
  **[docs, 0.2.49]**
- On the owner's 8 GB card, Strata held an 8K context, and only with nothing else on the card, not even
  GNOME's login screen. **[verified 2027-01-02, the owner]**

## R_qwen_npu — Qwen 3.5 4B on the NPU, through Lemonade and FastFlowLM

The owner's host: Lemonade's snap, its FastFlowLM 1.0.11 backend serving `qwen3.5:4b` (Q4_K, per
FastFlowLM's model card) on the HX 370's XDNA 2 NPU at `--ctx-len 65536`, against llama-server
b10438 on the 890M; one script drives both from the VM. Puri's shape is a 10.3K-token system
prompt and a tool, then a short question.

- A load takes 4.8–5.5 s and an unload 2.1–2.6 s; on the 890M, 1.9–2.5 s and 0.1–0.2 s.
  **[verified 2026-11-25]**
- A cold 10K-token prompt reads as fast as on the 890M: 17.9 s (565 tok/s) against 17.8 s
  (568 tok/s). **[verified 2026-11-25]**
- It writes 15.6 tok/s after a short prompt and 13.0 after the 10K one; the 890M, 20.8 and 19.3.
  **[verified 2026-11-25]**
- Its prefix cache saves the state at the end of the system prompt and tools, and at the end of
  the prompt, so an identical repeat resumes only from the first. **[docs]** A 10K-token user
  message sent twice took 17.9 s both times. **[verified 2026-11-25]**
- In Puri's shape the first question's first token comes after 20.4 s (the 890M: 19.9 s) and the
  next questions' after 1.4 s (0.6 s), 10,270 tokens cached. **[verified 2026-11-25]**
- On battery, btop's power reading is 9 W idle with the screen on, 27.5 W while the NPU reads or
  writes (80–100 % busy), and 43.5–44 W while the 890M does (100 % busy, fans on): 18.5 W above
  idle against 35 W. Under that load the NPU wrote 14.8 tok/s and read 547 tok/s, the 890M 20.4
  and 490, slower than it reads cool. So a token written costs 1.25 J against 1.7 J, and a cold
  10K-token prompt about 340 J against 720 J. **[verified 2026-11-25, the owner reading btop]**
- Thinking is on unless a request says otherwise, switched by a top-level `think` or by
  `chat_template_kwargs.enable_thinking`; in 1.0.11 a `think: false` sticks for later requests
  from any client, and `enable_thinking: true` doesn't undo it, `think: true` does.
  **[verified 2026-11-25]** 1.0.13's notes say settings no longer leak between requests. **[docs]**
- Puri's eval with thinking on, the router preset's sampling sent whole, stopped after its first
  14 tasks: 31 of 42 runs passed (74 %), where llama.cpp on the 890M passed 38 of 42 (90 %) the day
  before. The gap is tool calls in a loop: `drive-tampere` failed all three runs, one calling
  `place_search` over 30 times until the 600 s limit, where the 890M passed all three; 4 runs
  timed out, none on the 890M. **[verified 2026-11-25]**

## R_gnome_maps — GNOME Maps 49.3 answers no queries

Ubuntu 26.04's package, its JavaScript read out of the GResource.

- No GNOME Shell search provider; on the session bus only GApplication actions: `search(s)`,
  `osm-account-setup`, `shortcuts`, `quit`. `search` shows results in its window and returns
  nothing. **[verified 2026-11-21]**
- `geo:lat,lon` opens a nameless pin; `maps:q=…` or `--search` a search. No URI opens a route.
  **[src]**
- Handed an `https://www.openstreetmap.org/node/<id>` URL (or `way`, `relation`) as a file, it
  fetches the object from Overpass and shows it as a place, name and details; one with
  `mlat`/`mlon` and `zoom` gives a point. **[src]** Its desktop file runs `gapplication launch
  org.gnome.Maps %U`. **[verified 2026-11-21]**
- It geocodes through GraphHopper with a key in its source, finds categories through Overpass,
  routes with GraphHopper and Transitous, and draws `tile.openstreetmap.org`. **[src]**
- Its position comes from GeoClue **[src]**; Ubuntu's `geoclue.conf` sets no Wi-Fi geolocation
  URL. **[verified 2026-11-21]**

## R_osm_services — OpenStreetMap's free geocoders and routers

Tried from Vantaa on 2026-11-21; the specs' fixtures are these answers.

- Photon (`photon.komoot.io`): no key, no stated limit, throttles "extensive usage". **[docs]** It
  needs a bias point: "Prisma" alone finds Bolivia's; near Jumbo's `lat`/`lon`, Jumbo's. A name plus
  address finds the place itself; an address alone whichever business ranks first there.
  **[verified]**
- Photon finds no category near a point ("cafe" matches names 5–15 km off; "coffee" US counties),
  and returns no hours, phone or website, though OSM has them. **[verified]**
- Nominatim: a request a second, an identifying User-Agent, answers cached. **[docs]** Its
  structured `amenity=` in a bounded `viewbox` finds a kind of place, whatever its key (`cafe`,
  `supermarket`, `hotel`, `charging_station`), unsorted, with `extratags` hours; `lookup` by OSM id
  adds hours and website to many at once. **[verified]**
- Overpass `around:` finds the same, but calls an app relying on its public instance problematic.
  **[docs]**
- FOSSGIS's OSRM (`routing.openstreetmap.de`; car, bike, foot): a request a second, a User-Agent,
  non-commercial, a "fix the map" link shown. **[docs]** Its `table` gives distances and times to
  many points in one request; 6.3 km takes 8.8 min, where FOSSGIS's Valhalla says 12.7.
  **[verified]**
- Transitous (public transport): open-source, non-commercial apps, a User-Agent with name, version
  and contact. GraphHopper's free plan: 500 credits a day, non-commercial. **[docs]** None of these
  is in apt. **[verified]**
- openstreetmap.org in a browser shows `?mlat=…&mlon=…&zoom=17` as a marker, and `/node/<id>` as
  the object's page: highlighted on the map, its raw tags beside it. **[verified]**

## R_open_meteo — Open-Meteo's forecast API

Tried from Vantaa on 2026-11-22; the specs' fixture is that answer.

- One GET, `api.open-meteo.com/v1/forecast`, `current`, `daily` and `hourly` variables by name,
  `timezone=auto` for the place's own days; `forecast_days` 0–16, `past_days` 0–92. The answer is
  columns, one array per variable. No key, no User-Agent asked; under 10,000 calls a day,
  non-commercial; server AGPLv3, self-hostable. **[docs]**
- Data CC BY 4.0, plus its own terms: "You must include a link next to any location Open-Meteo data
  are displayed". **[docs]** CC BY's legal code asks credit only when you share "to the public".
  **[docs]**
- The sixteenth day comes back all nulls, its first hours aside: the models stop. **[verified]**
- A bad request is HTTP 400 `{"error": true, "reason": "…"}`, readable: "start_date is out of
  allowed range from 2026-08-21 to 2026-12-07". **[verified]**
- Its geocoder is GeoNames: towns and postcodes, no street addresses. **[docs]**

## R_shumate — libshumate 1.6~beta from Ruby, and OSM's tiles

OSM's [tile usage policy](https://operations.osmfoundation.org/policies/tiles/); the rest on
Broadway, Ruby-GNOME 4.3.4.

- `gir1.2-shumate-1.0` loads through GObject Introspection, as Adw does; `SimpleMap` draws zoom
  buttons, a scale and the source's license line, a `MarkerLayer` takes any widget, a `Button`'s
  click works, and a `PathLayer` draws a line. **[verified 2026-11-21]**
- `RasterRenderer.new(template)` takes a URL template, and fractional zoom levels. A `file://`
  template loads nothing; an HTTP server on 127.0.0.1 does. **[verified 2026-11-21]**
- No call fits the view to a set of points: `center_on` and a zoom level only. **[verified
  2026-11-21]**
- The inner `Map` zooms on the wheel through an `EventControllerScroll` and keeps the event from an
  enclosing `ScrolledWindow`; set to propagation phase none, the wheel reaches it. **[verified
  2026-11-21]**
- Its pan, a `GestureDrag`, never claims its sequence: inside a `WindowHandle`, a drag past the drag
  threshold moves the window. Claimed in `drag-update` past that threshold, the drag stays the map's
  and a click still reaches a marker's `Button`. **[verified 2026-11-21]**
- The tile downloader sends `libshumate/1.6.beta` whatever `Shumate.set_user_agent` says: it
  hard-codes the string, and main still does (2026-11-12). **[src]** Tiles reached a local server
  so; `tile.openstreetmap.org` serves that User-Agent. **[verified 2026-11-21]**
- OSM allows a map a human views; an app sends its own User-Agent, a library's default may be
  blocked; caching headers honoured, no prefetch, the attribution visible, the tile URL not
  hard-coded. **[docs]**

## R_siri_maps — Siri's places on macOS 27

On the owner's Mac, macOS 27.2.1.

- "Where is Vantaan Musiikki?" answers one street address, wrong: Kielotie 4, where OSM has
  Peltolantie 2. Under it a map, then "Call" and a car glyph with "Directions". **[verified
  2026-11-21]**
- Directions opens Apple Maps on the route from "My Location", behind the Siri card, which stays
  open. **[verified 2026-11-21]**
- "Coffee near me" asks nothing and uses the Mac's location: a map of two cafés, then a
  full-width pill per place — name, opening hours, a photo — with a car glyph opening directions.
  **[verified 2026-11-21]**

## R_gnome_music_mpris — MPRIS can't search, and GNOME Music can't be handed a track

- MPRIS, what every player and GNOME Shell's media widget speak, is a remote control: play, pause,
  next, `Shuffle`, `Metadata`, `OpenUri` of one URI, and an optional `Playlists` interface that
  starts one of the player's own playlists. No search, and no desktop standard says "play artist
  X". **[docs]**
- GNOME Music's `OpenUri` is `"""Not implemented."""` and `pass`, and its desktop file declares no
  `MimeType=`; its only levers are `ActivatePlaylist` on its own playlists and a writable
  `Shuffle`. **[src]** (`gnomemusic/mpris.py`, master, 2026-11-21)
- Ubuntu's localsearch reads MP3 tags alone without `localsearch-extractor-ffmpeg`; 26.04 installs
  only `libextract-mp3.so`. **[verified 2026-11-21]**

## R_rhythmbox_dbus — Rhythmbox 3.4.9 over D-Bus

Its source on GNOME's master, 2026-11-21; run headless on Ubuntu 26.04's 3.4.9-3ubuntu3.

- The `dbus-media-server` plugin, on by default and shipped with MPRIS in `rhythmbox-plugins`, which
  `rhythmbox` only recommends, owns `org.gnome.UPnP.MediaServer2.Rhythmbox`;
  its `…/Library` (the local library alone, no radio or podcasts) holds `artist`, `album`,
  `genre` and `all` containers, each with `ListContainers` and `ListItems`; no search,
  `SearchObjects` answering "search not supported". **[src]**
- A child's path keeps a name's alphanumerics and writes every other byte `_XX`; a lowercased
  path lists nothing, without an error. An album container is one name: two artists' "Greatest
  Hits" are one album. `ListContainers 0 0` gave all 826 artists of the owner's library at once.
  **[verified]**
- An item carries `DisplayName` (its title), `URLs` (one percent-encoded `file://` URI), `Artist`,
  `Album`, `Genre`, `Duration` in seconds and `TrackNumber`. **[src]** **[verified]**
- Any call to `org.gnome.Rhythmbox3` starts it by D-Bus activation, its window open; the media
  server and MPRIS names follow within a second. Its library is empty until the database loads,
  then whole: ~0.3 s after the media server's name, ~10 s on a first import. `…/all`'s
  `ItemCount` property stays 0; `…/Library`'s `ListContainers` counts live. **[verified]**
- A first import needs `org.gnome.rhythmbox.rhythmdb`'s `monitor-library`, upstream `false`: off,
  Rhythmbox never scans its `locations`. Ubuntu's desktop turns it on (`ubuntu-settings`'
  `10_ubuntu-settings.gschema.override`); a bare `ubuntu:26.04` leaves it off. On, the scan
  starts 10 s after the database loads. **[src]** **[verified]**
- `org.gnome.Rhythmbox3.PlayQueue`'s `ClearQueue` and `AddToQueue(s uri)` are what
  `rhythmbox-client --clear-queue --enqueue` calls. **[src]** Entries leave the queue as they
  play, so it never loops, whatever MPRIS `LoopStatus`. **[verified]**
- MPRIS `OpenUri` of a library track plays it at once, then the queue overrides the play order;
  after the last queued track the library carries on. MPRIS `Play` from stopped plays the
  sidebar's selected source instead. **[src]** **[verified]**
- `OpenUri` of a local `.m3u` imports it as a static playlist and plays nothing; each import adds
  another, named after the file, and no D-Bus call deletes one. **[src]** **[verified]**
- On Broadway with no sound server, `PlaybackStatus` reads `Playing`. The bus daemon hands its own
  environment to what it activates: a scratch `HOME` set inside `dbus-run-session` came too late,
  and the real dconf and `~/.cache/rhythmbox` got written. Through ALSA's PipeWire plugin it
  deadlocked on a track change now and then; with GStreamer's real sinks ranked `NONE`,
  `autoaudiosink` falls back to a fake one. **[verified]**

## R_dictation_tools — Linux dictation, November 2026

- Canonical's Myna, a technology preview since 12 Oct 2026, from `ppa:canonical-desktop-team/myna`
  and snaps: Ubuntu 24.04, 26.04 and 26.10, amd64, GNOME on Wayland only, in no archive. It types
  through IBus, a toggle that transcribes after the second press; Parakeet, Whisper or FunASR,
  local. No D-Bus API. **[docs]**
  ([blog](https://ubuntu.com/blog/myna-speech-to-text-technology-preview-available),
  [Discourse](https://discourse.ubuntu.com/t/introducing-myna-speech-to-text-for-ubuntu-desktop/84251),
  [OMG! Ubuntu](https://omgubuntu.co.uk/2026/08/testing-ubuntu-ai-voice-dictation))
- GNOME has only a [proposal](https://discourse.gnome.org/t/proposal-desktop-wide-offline-speech-to-text-dictation-support/35858)
  (June 2026) for a dictation service with a D-Bus API; no maintainer decision. **[docs]**
- Fedora packages [`ibus-speech-to-text`](https://github.com/PhilippeRo/IBus-Speech-To-Text)
  (Vosk); Ubuntu's archive has no IBus speech engine. **[docs]**

## R_whisper_server — whisper.cpp's `whisper-server` as a transcription server

Ubuntu 26.04's whisper.cpp 1.8.3, `ggml-small.en.bin` on 4 CPU threads of a Ryzen 7 PRO 4750U.

- 26.04's universe ships `whisper.cpp` (`whisper-server`, `whisper-cli`, `whisper-stream`) and
  ggml's Vulkan backend, but no model: the ggml weights come from Hugging Face. **[verified 2026-11-21]**
- Defaults: `--port 8080`, llama-server's too; `-l en`, not `auto`; `-t 4`. `--inference-path`
  replaces `/inference`, which then answers 404; an `.en` model ignores `-l`. **[verified]**
- At `--inference-path /v1/audio/transcriptions` it answers OpenAI's multipart `file` + `model`
  with `{"text": …}`, ignoring `model` and a `Bearer` key. **[verified]**
- A clip costs 7–8 s however short, silence included, the encoder always running a 30 s window:
  2 s → 7.3 s, 10 s → 14.4 s, 53 s → 17.5–20 s. **[verified]**
- The text starts with a space and breaks per segment. Silence, faint noise and a 0.3 s clip
  answer `" [BLANK_AUDIO]\n"`; with `suppress_nst=true`, Whisper's inventions `" you"` and
  `" Thank you."` instead. **[verified]** Whether a real room, keyboard and fan, still answers
  `[BLANK_AUDIO]` or an invention is untried. **[unverified]**
- Errors come as HTTP 200 with `{"error": …}`, which RubyLLM 2.2.2 reads as `text: nil` without
  raising. **[verified]**
- `temperature_inc=0` sent a clip cut mid-sentence into a 21 s repetition loop; `no_timestamps=true`
  was no faster and lost the punctuation. **[verified]**
- `pw-record --raw --rate 16000 --channels 1 --format s16 -` streams the PCM to stdout as it
  records, 32 KB/s. **[verified 2026-11-21]**
- It honours a request's `language` field over its `-l`, `auto` included. **[verified 2026-11-25, 1.9.2]**
- whisper.cpp publishes images, amd64 only: `ghcr.io/ggml-org/whisper.cpp:main-vulkan`, a 236 MB download,
  680 MB on disk, and `main-cuda`, 2.3 GB to download. Each has `whisper-server`, and
  `download-ggml-model.sh`, which skips a file that's there, a half-downloaded one too.
  **[verified 2026-12-29]**
- `docs/dictation.html`'s service ran from a Quadlet file on Fedora 45, podman 6, SELinux enforcing, on
  4 vCPUs with no GPU: Puri's own transcriber got a 4 s clip back in 3.5 s, 1.8 s with the language
  named; it held 679 MB, and stopped at once. Vulkan inside the container is untried. **[verified 2026-12-29]**
- That image answers `/health` with `{"status":"ok"}`; a multipart request with no `file` gets 400 at once,
  and 404 on any path but its own. **[verified 2026-12-29]**
- It takes no key ([whisper.cpp#4197](https://github.com/ggml-org/whisper.cpp/issues/4197)), and answers
  every request with `Access-Control-Allow-Origin: *`, so a web page can call it and read the answer.
  **[verified 2026-12-29]**

## R_whisper_cli — whisper.cpp's `whisper-cli`, once per clip

whisper.cpp 1.9.2, `ggml-small.bin`, a 3 s clip, `-l en`. **[verified 2026-11-25]**

- The owner's VM, 4 of 8 vCPUs of the HX 370, no GPU: 4.6–4.8 s a clip, 0.2 s of it the load
  from the page cache, 5.2 s cold; `whisper-server` 4.1 s a request, holding 680 MB idle.
- The owner's host, the 890M through Vulkan: 0.63 s a clip, 1.1 s the first; `whisper-server`
  0.31 s, 0.48 s the first.
- It loads llama.cpp's `libggml0` backends, so `libggml0-backend-vulkan` puts it on the GPU.
  With lavapipe the only Vulkan device, ggml finds none and it stays on the CPU (1.8.3,
  `R_llama_list_devices`).
- `-l auto` runs the encoder twice, once to detect the language: 9.9–11.5 s for that clip on the
  CPU. Both binaries default to `-l en`.
- `-f - -otxt -np -nt` reads the WAV from stdin and prints only the text, a segment a line,
  writing no file; `-f -` without `-otxt` prints nothing.
- `-np` hides the reason for a failure too: a missing model says only "error: failed to
  initialize whisper context", exit 3.
- Fedora 45's whisper.cpp package has no `whisper-cli`.

## R_llama_cpp_apt — What Ubuntu 26.04's llama.cpp packages ship

`llama.cpp-tools` 8681+dfsg-1 and `libggml0` 0.9.11-1, read with `apt-cache` and `dpkg-deb`,
nothing installed or run. **[verified 2026-11-23]**

- `llama.cpp-tools` ships a system service, `llama-server.service`, off until enabled: it runs as
  `_llama-server`, caches in `/var/cache/llama-server`, and reads `/etc/default/llama-server`,
  which documents `LLAMA_ARG_HF_REPO` (one model, from Hugging Face), `LLAMA_ARG_CTX_SIZE` and
  `LLAMA_API_KEY`.
- The `llama.cpp` metapackage also recommends `llama.cpp-tools-extra` and `python3-gguf`.
- The GPU backends are packages of their own, which `libggml0` only suggests: BLAS, CUDA, HIP and
  Vulkan. The archive has `libggml0-backend-vulkan` (55 MB installed; it suggests
  `mesa-vulkan-drivers` and `nvidia-vulkan-icd`) and `-hip`, but no `-cuda`.

## R_podman_gpu — NVIDIA's graphics in a rootless podman container

NVIDIA's container toolkit docs, Launchpad, and podman 5.7.0 on the owner's VM.

- NVIDIA's driver must match the host's kernel module, so it reaches a container only from the
  host: `nvidia-ctk cdi generate` writes a CDI spec of its devices, libraries and config files,
  and `podman run --device nvidia.com/gpu=all` mounts them, rootless too. NVIDIA's example adds
  `--security-opt=label=disable` for SELinux. **[docs]**
- From toolkit 1.18, `nvidia-cdi-refresh` rewrites the spec, `/var/run/cdi/nvidia.yaml`, at boot
  and whenever the driver is installed or upgraded. **[docs]**
- Whether the spec brings NVIDIA's Vulkan driver into a Vulkan image, such as ggml-org's
  `server-vulkan`, is untried. **[unverified]**
- Ubuntu 26.04 has `libnvidia-container` 1.19.0 in `resolute-updates` (2026-11-17), but
  `nvidia-container-toolkit`, the one with `nvidia-ctk`, only in `resolute-proposed` (1.19.0,
  2026-11-13); 26.10 has it in the release. **[verified 2026-12-21, apt-cache and Launchpad]**
- Fedora's `golang-github-nvidia-container-toolkit` was orphaned and failed to build for F44; a
  new `nvidia-container-toolkit` awaits review for F45. **[unverified]**, from Bugzilla's search
  snippets.
- `podman run --rm` of a pulled image, running `true`, takes 0.29–0.31 s, with `--network none`
  and pasta alike. **[verified 2026-12-21]**

## R_llama_cpp_image — ggml-org's `server-vulkan` image as Puri's llama-server

`ghcr.io/ggml-org/llama.cpp:server-vulkan`, b13559 (`sha256:53f16bfc…`), rootless podman 5.7.0 on
the owner's VM, no GPU, Qwen 3.5 4B from the hub cache. **[verified 2026-12-21]**

- 924 MB, pulled in 32 s. Its entrypoint is `/app/llama-server`; its `LLAMA_ARG_HOST=0.0.0.0` and
  `LLAMA_ARG_PORT=8080` give way to `--host` and `--port`, with a warning. No healthcheck.
- It takes Puri's arguments, `--cors-origins` included, under `--network host`, the hub cache
  mounted read-only at its own path, `HF_HOME` or `LLAMA_CACHE` naming it. `/health` answered
  2–24 s after the start, apt's 8681 10–19 s, on a VM another container was loading.
- `-e LLAMA_API_KEY` with no value copies the key from podman's environment: on neither command
  line, and `/props` answers 401 without it.
- Its `/v1/models` answers 401 without the key, where 8681's lists the model (`R_llama_models`).
  pikuri-conversations' probe sends the conversation's key to it and to `/props`. **[src]**
- With no Vulkan device, `--list-devices` prints "Available devices:" and "  (none)", where
  8681 prints the header alone (`R_llama_list_devices`).
- On the owner's host, b13043 through `--device /dev/dri` lists `Vulkan0: AMD Radeon 890M
  Graphics (RADV STRIX1) (88064 MiB, 79119 MiB free)`. **[verified 2026-12-21, b13043]**
- `setpriv --pdeathsig TERM` on the podman client: the client passes TERM on, the container stops
  and `--rm` removes it. A client killed outright leaves the container serving; a `podman run
  --replace` of the same name stops it first, the old server answering `/health` while it stops.

## R_llama_quadlet — `server-vulkan` as a user's systemd service, through a Quadlet file

`docs/server.html`'s own commands with a 135M model: Ubuntu 26.04 on podman 5.7.0 in a VM, and
Fedora 45 on 6.2.1 with SELinux enforcing. No real GPU in either. **[verified 2026-12-29, b13741]**

- Ubuntu's podman package ships Quadlet's generator. A `.container` file in
  `~/.config/containers/systemd` with `WantedBy=default.target` starts at login, or at boot with
  linger on; `systemctl enable` has no part in it.
- Ubuntu's render node is `0660`, group `render`, opened to whoever sits at the screen by an ACL;
  with nobody there, the container gets it only with the user in `render` and
  `GroupAdd=keep-groups`, and is denied without either. Fedora's is `0666`.
- `AddDevice=-/dev/dri` skips a missing node when systemd reads the file, not at the start: a node
  gone since fails the service until a `daemon-reload`.
- `LLAMA_API_KEY=` with nothing after it runs the server with no key at all. Fedora 45 Workstation
  may have no `openssl` command to make one with; `od` is there.
- `/v1/models` answers 401 without the key, where 8681's lists the model (`R_llama_models`).
- A `~/.config/systemd/user/llama-server.service` wins over the Quadlet file of the same name.
- With the model cached, `-hf` starts with no network too, some 10 s later when DNS doesn't answer.
- apt's 8681 takes the key from `LLAMA_API_KEY` in an `EnvironmentFile` too.
- `server-cuda` is a 2.7 GB download to `server-vulkan`'s 322 MB. NVIDIA's own repository has the
  container toolkit at 1.20.3, tested on Ubuntu 26.04, Fedora not listed; 1.20.2's CDI specs keep
  rootless containers from starting. **[docs]**

## R_llama_loading — What llama-server answers while it loads its model

b13741, `server-vulkan` in rootless podman with a published port, a 135M model, no GPU, a key set.
**[verified 2026-12-29]**

- `/health`, `/v1/models` and `/props` all answer 503, `{"error":{"message":"Loading model",
  "type":"unavailable_error","code":503}}`, with no key given. It listens before `-hf` downloads,
  so a first download answers so too, from start to end.
- Loaded, `/health` answers 200 without the key; the other two then say 401, some 50 ms sooner.
- For about half a second after the container starts, nothing listens in it yet: podman's port
  accepts the connection and resets it, or refuses it.
- `/v1/models` names an `-hf` model as the command line did, `org/repo-GGUF:Q4_K_M`, where 8681
  gives the file's name (`R_llama_models`).

## R_llama_router_loading — What a llama.cpp router says while it loads a model

`server-vulkan` in rootless podman, a `--models-preset` of a 135M `hf-repo` model and one whose file
isn't there, `--models-max 1`. **[verified 2026-12-30, b13741]**

- `/health` is 200 whatever the models do. A model's `status.value` in `/v1/models` is `unloaded`,
  `loading`, `loaded` or `sleeping`; while a preset's model downloads it is `loading`, and the entry
  has `"progress": {"<url>": {"done": 119027, "total": 105454432}}`.
- `GET /props?model=` loads the model and answers once it's loaded, a download included. When the
  load fails it answers 500, "model name=broken failed to load", and the entry's `status` turns
  `unloaded` with `"failed": true` and an `exit_code`; why is in the router's log alone.
- At the limit of loaded models such a request waits, and the router unloads another;
  `POST /models/load` fails, "model limit reached, try again later". With `--no-models-autoload` the
  request answers 400, "model is not loaded". **[src, `server-models.cpp`, master on 2026-12-30]**
- A client that hangs up doesn't stop the load. **[src]**

## R_llama_server_embedded — `llama-server` as another program's child

Ubuntu 26.10's llama.cpp b10438. **[verified 2026-11-25]**

- Its default CORS approves every origin, credentials included, and it takes no key unless given
  one, so a web page may use the model as far as the browser reaches `localhost`. `/slots` shows
  no prompt text.
- `--cors-origins localhost` stops a page reading an answer, but a request needing no preflight
  still runs; only a key stops that.
- apt's 8681 has no `--cors-origins`: it exits at once with "error: invalid argument:
  --cors-origins". **[verified 2026-12-21, 8681]**
- `LLAMA_API_KEY` sets the key off the command line, which `/proc` shows every user: `/props`
  answers 401 without it, 200 with it.
- `--offline` on an empty cache exits at once, trying no download, and says only "exactly one out
  metadata, path_model, and file must be defined".
- `--fit`, on by default, adjusts only the arguments left unset (`llama-server --help`). **[docs]**
- `setpriv --pdeathsig TERM` (util-linux) has the kernel signal the child when the thread that
  spawned it ends, the parent's `SIGKILL` included.
- Qwen 3.5 4B Q4_K_M answers `/health` some 7 s after the spawn on the VM's CPU.

## R_hub_cache — Hugging Face's hub cache, as llama.cpp's `-hf` and apt's `hf` use it

b10438, `HF_ENDPOINT` pointed at a dead port; `python3-huggingface-hub` 1.23.0 run from its
unpacked `.deb`s. **[verified 2026-11-25]**

- `-hf` reads and writes `~/.cache/huggingface/hub` in `huggingface_hub`'s layout:
  `models--<org>--<repo>/blobs/<sha256>`, `snapshots/<commit>/<file>` a link to its blob, and
  `refs/main` holding the commit.
- `LLAMA_CACHE` wins over `HF_HUB_CACHE`; `HF_HOME` and `XDG_CACHE_HOME` each move it too.
- Offline, it finds the file through `refs/main` alone: a hand-built cache whose `refs/main`
  named a made-up commit loaded.
## R_llama_list_devices — What `llama-server --list-devices` prints

b10438 on the owner's VM, no GPU backend installed. **[verified 2026-11-25]**

- "Available devices:", then one line per device, `  %s: %s (%zu MiB, %zu MiB free)` (the
  format string in `libllama-common.so`): its name, its description, its memory in all and
  free. `Vulkan0: AMD Radeon 890M Graphics (RADV …) (… MiB, … MiB free)` is the shape.
- With no device but the CPU, "  (none)": the CPU is never listed.
- Mesa's lavapipe isn't listed: apt's 8681 with `libggml0-backend-vulkan`, on the VM whose only
  Vulkan device is lavapipe (its virtio-gpu has virgl, no Venus), says "ggml_vulkan: No devices
  found." and prints the header alone, not even "(none)". ggml skips a Vulkan device of the CPU
  type unless `GGML_VK_VISIBLE_DEVICES` names it; `=0` lists `Vulkan0: llvmpipe (LLVM 21.1.8, 256
  bits) (8767 MiB, 6321 MiB free)` and warns "Device type is CPU. This is probably not the device
  you want." **[verified 2026-11-25]**
- Forced, lavapipe is 15–55× slower than ggml's own CPU backend on the VM's 8 vCPUs
  (`llama-bench`, `-ngl 99`): SmolLM2 135M Q4_K_M 33 t/s reading the prompt and 14 t/s writing,
  against 941 and 269; Qwen 3.5 4B Q4_K_M 1.2 and 1.0, against 66 and 13. **[verified 2026-11-25]**
- Unverified: what an integrated GPU's total reads, the firmware's share or what the kernel
  lends it besides.

## R_llama_models — What llama-server's `/v1/models` lists

apt's 8681, one model, on the owner's VM, and the owner's router. **[verified 2026-11-25]**

- A router lists every preset, `{"id": "Ornith-1.5", "aliases": [], "owned_by": "llamacpp",
  "status": {"value": "unloaded"}, …}`, and the listing loads none of them.
- A llama-server of one model lists it by its file's name, `SmolLM2-135M-Q4_K_M.gguf`, with no
  `status`, and answers a chat request whatever model it names.
- `/v1/models` and `/health` answer without the key, or with a wrong one; chat and `/props` say
  401.

## R_localsearch_cli — localsearch 3.11's command line, as the setup asks it

localsearch 3.11.2 on the owner's VM. **[verified 2026-11-25]**

- `localsearch info FILE` exits 0 for an indexed file, printing its properties, and 1 for one it
  doesn't hold, with "No metadata available for that URI".
- `localsearch status` ends "Indexer is idle" once it has read everything; its words follow the
  locale, so `LC_ALL=C.UTF-8` reads them in English.
- `org.freedesktop.Tracker3.Miner.Files index-recursive-directories` holds the Search Locations:
  paths, `$HOME`, and `&DOCUMENTS`-style names for the desktop's own folders.
- `localsearch reset --file FILE` erases what the index holds of FILE, recursively, and asks for
  it to be read again at once; plain `reset` erases the whole index. **[docs, its man page]**
  Unverified: that the folder's office files then come back with their text, once
  `localsearch-extractor-office` is installed.

## R_tailscale_serve — Tailscale Serve in front of llama-server and whisper-server

Tailscale's `main` and its docs (kb 1242, 1312, 1153), read 2026-11-22; the owner runs both
servers behind it, from the snap.

- On Ubuntu it comes as the `tailscale` snap, published by Canonical (verified publisher) and
  strictly confined: 1.102.3 on `latest/stable`. Its listed limits are `tailscale ssh`, `tailscale
  cert` to paths outside the snap's, `tailscale update` and `tailscale drive share`. **[docs]**
  (`snap info tailscale`, 2026-11-24)
- `tailscale serve` works from the snap, in front of llama-server and whisper-server.
  **[verified 2026-11-24, on the owner's machine]**

- A proxy mount drops its path before forwarding: `/llama/v1/x` reaches `http://127.0.0.1:8080`
  as `/v1/x`. The longest mount wins, and a bare `/llama` is proxied, never redirected.
  **[src]** (`ipnlocal/serve.go`, tailscale#6571)
- Neither the proxy nor its server sets a timeout, so a long turn ends only when one side closes.
  **[src]**
- No password, basic auth or bearer check of its own: the tailnet's access policy gates it, per
  port, and it hands the backend `Tailscale-User-Login` and friends, none for a tagged device.
  **[docs]**
- HTTPS needs MagicDNS and HTTPS Certificates on, which publish the machine names and the
  tailnet's name to the public CT ledger; `--bg` survives a reboot. **[docs]**
- pikuri keeps a server URL's path: `…/llama` dials `…/llama/v1/…` and probes `…/llama/props`.
  **[src]**
- llama-server's `--api-prefix` and whisper-server's `--request-path` serve under a path of their
  own, which a proxy that strips the path doesn't need. **[src]**
- With `--api-key-file`, llama-server still answers `/health` and its web page without the key,
  but the page's scripts and stylesheet want it, so the page stays a dead form. Ubuntu's
  `llama.cpp-tools` serves the UI from a directory, which upstream keeps behind the key on purpose
  ([llama.cpp#22038](https://github.com/ggml-org/llama.cpp/pull/22038)). **[src]**
