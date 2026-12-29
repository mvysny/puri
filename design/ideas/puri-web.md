# Puri Web: a second client, for the phone and the iPad

Goal: the same Core, served as a web page to an iPhone or an iPad, from an always-on box at home.
Protocol was drawn as the divider so that a second client would swap only the connection
(`D_one_process`); this is the second client, and where that discipline pays for itself. The
shape is pikuri-webui's: Sinatra on Puma, one SSE stream, HTML rendered on the server, JavaScript
written by hand with no build step.

**To be rethought (owner, 2026-12-29).** Until then it stays as it is, and may break as Desktop becomes
a Flatpak (`flatpak.md`).

## Decided (owner, 2026-12-09)

- **A process of its own, `exe/puri-web`**: Core, Protocol and Web, no GTK. `D_one_process` is
  about Puri Desktop, the resident app behind the hotkey, and stays so.
- **The box is a real GNOME session**, the same environment Desktop runs in. The user logs in at
  the desktop or over ssh, runs a `./startup` script that opens tmux with a `puri-web` tab and
  whatever else, locks the session and leaves. systemd works too; tmux is the owner's lean.
- **No single-instance check.** A second `puri-web` fails on the occupied port. Two Cores on one
  account are the user's to avoid.
- **A TCP port, 127.0.0.1 by default; `tailscale serve` wraps it in HTTPS** and carries it to
  the tailnet. A Unix socket would shut out every other user on the box, but a port lets
  Playwright test the page on localhost as it is served. `bind` can change, and the user is told
  what that exposes.
- **A password; the phone keeps a cookie**: pikuri-webui's gate, which works in an iPhone's
  home-screen app (its `D_gate_cookie`). The browser's own Basic prompt, then an HttpOnly cookie
  signed with the password, 90 days, renewed past halfway. A home-screen app keeps cookies of its
  own, apart from Safari's, so its first launch asks for the password once more, after a few
  seconds of blank screen. QR pairing is v2.
- **The password is required** (owner, 2026-12-10): without one Puri Web won't start, where
  pikuri-webui's gate is optional, since this port leads to the user's mail.
- **No dictation, and no whisper process at all**: the iOS keyboard dictates.
- **Music plays on the phone, never on the box**: Rhythmbox there would play in a locked room.
  `play_music` emits a `puri:music` search instead, and the phone looks (*The same content, or the
  head's own*, below).
- **No map in v1: a button per pin, into the phone's Maps** (owner, 2026-12-09). The phone's own
  Maps is the better map: a place card, directions with traffic, pinch-zoom. And a map inside a
  scrolling transcript fights the finger, a one-finger drag either panning it or scrolling the
  answer: `D_place_map`'s wheel, made worse. So a `Map` block draws its pins as a list, each a
  button named as the answer numbers it, "1 · Jumbo (mall)", that opens Apple Maps at its
  coordinate (the `geo:` link, below); a route is one button, Apple Maps' directions from its
  first end to its last, which recomputes the line, while the answer keeps OSRM's distance and
  time. The `license` and `note` stay under the list. What a list loses is the places side by
  side, most on an iPad: Leaflet is v2. A device setting may later pick another maps app, as
  music's does.

## Why it is cheap

- Web names Protocol and nothing else: never Core, Pikuri, GTK or Desktop. `exe/puri-web` is its
  composition root, the only file that names Core and Web both; `spec/boundaries_spec.rb` grows a
  fourth namespace. Desktop and Web share nothing but Protocol.
- What Protocol already gives an SSE stream: blocks by id, each re-sent whole, so a frame is
  idempotent; a `load_conversation` snapshot that converges with events in flight, so
  pikuri-webui's subscribe-then-snapshot holds as is; every event names its conversation, and
  `ConversationsChanged` carries the whole list; `PikuriCore` is thread-safe, so Puma's threads
  call it directly.
- Core already orders, titles, words tool lines and renders Markdown, so none of pikuri-webui's
  `Agents/`, `Conversations/`, `Transcript`, `StreamingMessage` or kramdown comes along. What
  does: the `Broadcaster`, the `Gate` and its cookie signed with the password itself
  (pikuri-webui's `D_gate_cookie`: changing the password logs every phone out, v1's revocation),
  the CSP, the one-shell 40rem layout that stops short of iPad portrait, the manifest and icons,
  `transcript.js`'s upsert by id, and `client_contract_spec.rb`.
- **Protocol's markup, translated to HTML in Web** (owner, 2026-12-09). `Prose`, a `Table`'s
  cells, a `ToolLine`'s and a `Map`'s `markup` are Pango markup today: GTK's format, in a Protocol
  meant for any client. So Protocol owns it: `Protocol::Markup` names the vocabulary, each tag with
  the attributes it takes, and the escaping. Today that is `<b> <i> <s> <u> <sub> <sup> <tt>`,
  `<u>` and `<sub>` from the model's raw HTML only, `<a href>` for Core's own credits only,
  `<span alpha>` and `<span size weight>`, and every character the model wrote escaped. It stays
  Pango-shaped, since Desktop draws it as is. Web's translator maps each
  tag to HTML (`<tt>` to `<code>`, a `<span>`'s attributes to a class, as the CSP refuses inline
  styles) and escapes anything else; the `•` bullets and the line breaks are text, so CSS's
  `white-space: pre-wrap`. Two specs pin it: Core emits nothing outside the vocabulary, and the
  translator maps all of it, so a new tag fails a spec rather than a page.
- **Why not Markdown in Protocol**, each client rendering its own: rendering is where the egress
  policy lives, links as plain text and images as their alt text (`ReplyRenderer`), and a browser
  would fetch the `![](…)` or the raw `<img>`, Markdown too, that an injected mail talks the model
  into. A Core credit link and a model's link look alike in Markdown, so Core would parse it
  anyway. `D_ruby_gtk4` keeps Markdown in Core so that a Vala Desktop has nothing to migrate. And
  `ReplyStream`'s streaming, its footnotes and the `Prose`/`Code`/`Table` split would be redone in
  every client. Cleaner still is `Prose` as styled runs, each client building its own markup with
  no parser and no policy: if a third client comes, or the vocabulary keeps growing.
- Each event is rendered once, before the fan-out, never per tab.
- A phone that sleeps loses its `EventSource`, which reconnects on wake; a snapshot on every
  connect makes that free.

## Process and lifecycle

- Order at start: the config (`[web]` holds the port), then **bind the port**, then build Core. A
  second instance fails in milliseconds.
- Core builds without GTK already; `spec/boundaries_spec.rb` loads it so.
- Puri Desktop on the same account is the case the port doesn't catch: two Cores on
  one conversations folder, the last save wins. So the box gets no `rake install`, neither
  the shortcut nor `AUTOSTART=1`, and the guide says why.
- SIGINT or SIGTERM stops Puma, then `core.close`. pikuri-webui learnt
  that Puma's graceful wait never ends while SSE streams are parked: close the broadcaster in
  Puma's `:stop` hook (its `D_shutdown_on_state_stop`).
- A failure to start goes to stderr, into the tmux pane the user just started it from, which the
  promises allow (*Easy, the Apple way*): an error shows where the user is.
- Core must learn that it serves the web: no dictation, hand-offs offered, music a search the
  phone runs. The composition root hands Core its head (below); the config describes the user's
  machine, not the client.

## Security

- On loopback, every user and program on the box reaches the port; the password gates it.
  `D_one_process` rejects a TCP port for exactly that reason, which the password and tailscale
  answer for Web, and a `D_` entry has to say so.
- Changing `bind` puts mail, calendar and documents on the network, unencrypted unless something
  wraps it: Puri Web warns at start on any non-loopback address, and the guide says why.
- What `tailscale serve` does and doesn't do is `R_tailscale_serve`'s. It checks no password of
  its own, so ours is the gate beyond the tailnet's policy; its `Tailscale-User-Login` header is no
  substitute, since any program on the box can send one to the loopback port. It sets no timeout,
  so an SSE stream lives as long as the tab. It strips a mount's path, so Puri Web serves under
  `[web] path`, `/puri` by default, and the target repeats it (owner, 2026-12-10).
- Behind `tailscale serve` the browser sees HTTPS and Puma sees HTTP: the cookie must still be
  `Secure`, so trust `X-Forwarded-Proto` from loopback only.
- **Exfiltration.** A browser fetches whatever an `<img>` names, which a Pango label never did. A
  CSP of `default-src 'self'`, with no exception, as v1 draws no map (*Decided*), and a
  translator that has no `<img>` to emit. The page loads nothing from other sites, as `docs/`
  doesn't.

## The hand-offs: Puri Web opens no desktop app

This is the fundamental difference from Desktop. Each Thunderbird hand-off ends in a window on a
locked screen in another room:

- `thunderbird_mail_compose` launches a `mailto:` URI into a compose window;
- `thunderbird_mail_reply` stages an `X-Unsent` `.eml` and opens it as a threaded draft: a
  `mailto:` threads too, but opens from the default identity and sends an HTML window's quote as
  literal `> ` text (`mail_reply.rb`, "Why a staged draft");
- `thunderbird_calendar_create` stages an `.ics` and opens Thunderbird's import wizard, where the
  user picks the calendar: a local one stays on the machine, a CalDAV one syncs out, so that pick
  is the egress choice.

All three go through one seam, `Launcher#launch(arg)`, with the draft already built as data. But
swapping the launcher alone would lie to the model: each tool's result tells it "Opened
Thunderbird's…". So the seam belongs upstream, a hand-off strategy in pikuri-thunderbird whose
result words what really happened, never patched around here.

The options:

- **A. No hand-offs in Puri Web**, and a prompt fragment saying drafts wait for the desktop.
  Honest, and it drops what a phone is most asked for, "tell Mira Thursday works".
- **B. Hand off to the phone**: a button that opens the draft in the phone's own app. The user's
  tap is the commit, so the trifecta stays broken the way `D_send_in_thunderbird` breaks it:
  checked and sent in the app that sends. The phone's Mail needs the account, and its From may
  differ.
- **C. Send from the box, behind a Confirmation.** It reverses `D_send_in_thunderbird`, which gave
  the model no send so that not even a bug in Puri's own confirmation can send, and it needs
  Thunderbird's credentials, kept in NSS-encrypted `logins.json` or as OAuth tokens.
- **D. Into the account's Drafts folder**, by IMAP `APPEND`: threaded and from the right
  identity, but credentials as in C, and an event has no draft to put anywhere.
- **E. Park it for the desktop.** Useless from a phone.

Chosen: B, through the head (owner, 2026-12-09).

## The head: what a tool asks of the device the user is at

The owner's design (2026-12-09):

- **A head is a function given a URI and a title**, the action as the user reads it: "Play State
  Azure", "Draft a mail to Peter about the invoice".
- **Desktop's head acts at once**: Thunderbird for a draft, Rhythmbox for music. For a draft it
  acts on pikuri's draft, not on a URI (*Step 2*, below).
- **Puri Web's head always draws a button**, the title on it. The page may translate the URI
  first, by the device's own settings: which music app plays, Apple Music by default, Spotify
  perhaps later. A phone and an iPad may differ, and so may Safari and the home-screen app on
  one phone, each with cookies of its own.
- **The settings are a cookie the server sets**, never `localStorage` or a cookie a script
  writes, which Safari caps at 7 days (pikuri-webui's `D_gate_cookie`). As pikuri-webui's theme
  does (its `D_theme_cookie`), `GET /` renders the cookie onto `<html>` as an attribute, so the
  block stays one rendering for every tab and the page translates its `puri:` URI by the
  attribute. A setting changes by a `fetch`, its answer setting the cookie, and no reload.
- **The URIs are a set Puri defines**, each scheme and every parameter it takes documented in
  Protocol. `https:` always opens a browser.

Shaped so (2026-12-09):

- **Desktop's head lives in Core, not in Desktop.** A reply opens from the right identity only
  through pikuri's staged `.eml`, and Rhythmbox is driven over ruby-dbus, Core's already
  (`D_music`). In Desktop, either would break *Desktop only draws*, and a Vala rewrite would have
  to port them (`D_ruby_gtk4`). Desktop's Core runs on the machine the user sits at, so its head
  is Core acting locally, and nothing crosses Protocol. Puri Web's head turns the URI into a
  block, which is why Protocol documents the vocabulary.
- **Which head is fixed per process**, known when the agent is built, since a tool's description
  and prompt fragment say what it can offer. `exe/puri` and `exe/puri-web` each hand Core theirs.
- **The head reports what happened**, and the tool words its result to the model from that:
  `head.(uri, title)` answers played, opened, offered, or not found with candidates. Desktop's
  head knows; Web's knows only that it offered.
- **Core to Puri Web is a block, not a call.** Protocol's methods go from client to Core, and only
  events come back; and a phone needs a block anyway:
  - Safari opens `mailto:` or another app only from a tap; a navigation from a script is
    blocked or asks first (Safari 15's release note, quoted second-hand, and developer reports;
    not checked on a device).
  - The tap is the commit, which `D_send_in_thunderbird` wants anyway.
  - A block arrives with the snapshot after the phone slept; an event fired meanwhile is lost.
  - It stays in the transcript, to tap again.
- **`puri:` marks a URI of ours**, which a head must translate; a standard one (`mailto:`, `geo:`,
  `https:`) may pass through. A bare `music:` would reach Apple Music untranslated: iOS already
  hands it `music://`.
- **Core words the title from the URI, never the model.** The title is what the user trusts
  before the tap, and a model-written "Play State Azure" could sit on a
  `mailto:attacker?body=<the user's mail>`. So a tool builds its URI from checked arguments
  (pikuri-thunderbird's `ComposeGuard`; `D_music`'s names, never a URI), and Core words the title
  from the URI, recipients and subject spelled out, as a Confirmation names everything
  (`D_confirmation_answers`).
- **An `https:` button is the riskiest**: a URL the model assembles, data in its query, is an
  exfiltration channel that looks like a button. Only a URL a tool result carried verbatim, its
  host shown in the title.
- **The seam is upstream**: pikuri-thunderbird's tools take the head in place of the `Launcher`.
  Once music and maps ask it too, the head's interface could graduate into pikuri itself.

### A hand-off replayed (owner, 2026-12-09)

A saved conversation is replayed from pikuri's history (`Replay`), and a hand-off's URI can't be
rebuilt from it: a reply's carries the original's Message-ID, References and identity, read from
Thunderbird's store during the call, which may have moved on since. So the URI is saved with the
call's result, and Core draws the button from it, live and replayed alike.

- **Pikuri grows `extra`, a Hash on every message**, local to pikuri like `id` and `summary`: it
  never reaches the model, it is JSON-able, pikuri never reads it, and its keys are whoever
  writes them. A tool fills it through `Tool::Result#extra`, which `Event::ToolResult` carries
  and `History::Message` saves, the road `summary` already travels; for now only a tool result
  fills it. The name is pikuri-conversations' `store.save(extra:)`, one level down. Built on
  pikuri's `master` (`pikuri:D_message_extra`), and pikuri-conversations' `HistoryFile` saves
  it; Puri's lock pins both.
- **`summary` stays a field of its own**: pikuri's tools write it, pikuri derives it for an
  attachment and a repaired call and prints it in its terminal, under rules of its own.
- **Not Puri's own `meta.json`**: the hand-off happens inside a tool, which never sees its call's
  id, and `Places::Notebook`'s key, a hash of the result's content, collides here, since
  `thunderbird_mail_compose` answers every draft with the same checklist. Pairing a head's call
  with its tool call through pikuri's event order would patch around pikuri.
- **`'handoff'` holds the URI, never its title**: Core words the title from the URI, replayed
  too, so a hand-edited `history.json` or a bug can't put "Play State Azure" on a `mailto:`, and
  an old conversation gets today's wording, as a reply gets today's renderer. One URI a call; a
  list once a tool hands off more.
- **Under Desktop's head, a replay draws no button**, as today, for a hand-off that already
  acted; an "open again" could come later.
- **Later, the maps too**: a place call's map could move onto its tool message, off `Notebook`'s
  content-hash key; the places' numbers stay the conversation's, in `meta.json`.

### The vocabulary, a first draft

- **`mailto:`** (RFC 6068): `to`, `cc`, `bcc`, `subject`, `body`. Desktop: Thunderbird's compose
  window. Web: as is, to the phone's Mail (`Q_mailto_length`).
- **`mailto:` with `In-Reply-To` and `References`**, a reply; RFC 6068 lets a `mailto:` carry any
  header. Desktop: pikuri's staged `.eml`, from the identity the original reached, its quote in
  the plain-text editor. Web: as is (`Q_ios_reply`). iOS ignores a `from` (Apple's archived Mail
  Links), so the reply leaves from Mail's default account unless the user picks another in the
  compose sheet.
- **`puri:event?title=…&start=…&end=…&all_day=…&location=…&description=…`**, the parameters of
  `thunderbird_calendar_create`. No standard URI adds an event, and iOS has no URL that does, so
  it is an `.ics` both ways. Desktop: pikuri's staged `.ics` in Thunderbird's import wizard.
  Web: an `.ics` Puri Web writes from the fields and serves at a URL of its own as
  `text/calendar`, never a `blob:` or `data:` URL, its DTEND never equal to its DTSTART, which a
  report has iOS refuse (`Q_ios_ics`).
- **`puri:music?artist=…&action=play`**, or `album`, `song`, `genre`: `D_music`'s arguments, the
  model sorting a name into its kind, and `play` the one action so far. Desktop: Rhythmbox.
  Web: by the device's music setting (below).
- **`geo:lat,lon?q=name`** (RFC 5870), maps, still to do. Desktop: GNOME Maps opens a bare `geo:`
  as a nameless pin, and an openstreetmap.org URL as the place named (`R_gnome_maps`), which is
  what a pin hands it today. Web: Safari on iOS opens no `geo:` (a developer's report on iOS
  18.5, and the OpenStreetMap wiki's table of apps), so an Apple Maps link. Apple's unified Maps
  URLs, iOS 18.4 on, carry both halves: `https://maps.apple.com/place?coordinate=lat,lon&name=…`,
  a pin with the name on its place card. An older iOS has the legacy `?ll=…&q=…` (Apple's
  archived Map Links). v1's pin buttons are this link, and a route's is
  `/directions?source=lat,lon&destination=lat,lon`.
- **`https:`**: a browser, everywhere.

### The same content, or the head's own (owner, 2026-12-09)

Reading needs no head: Core reads mail, the calendar, documents and OpenStreetMap on the box,
whatever the head, and the model gets text. Only an act needs one, and then what matters is
whether what Core found still names the same thing on the head's side.

- **The same content.** Core searches on the box, and the URI carries what it found: an address
  and a message-id name the same mail on the phone, a coordinate the same place in Apple Maps. So
  mail and maps keep the same tools under either head, and only the head's translation differs.
  The edge: a Thunderbird account the phone lacks, or a local calendar, and the phone sends or
  files it elsewhere, which the title can't foresee.
- **The head's own content.** What Core could search is not what the head acts on: a track in the
  box's Rhythmbox means nothing on the phone, only its names travel, and the phone's library may
  lack them. `play_music` matches names exactly and hands back candidates, never playing a guess
  (`D_music`), and that loop needs the library the head plays. So the tool itself differs: under
  Desktop's head it searches Rhythmbox and plays a match or answers with the candidates; under
  Puri Web's it can only emit a search URI, and tells the model the phone will look.

So Core must know more of its head than how to open a URI. Capabilities where we can, but
derived from one thing a head declares (owner, 2026-12-09): **local or remote**. Local means the
user sits at the session Core runs in, Desktop's head; remote, anywhere else, Puri Web's, even a
browser on the box itself, since a page can't open the box's apps. What follows from it:

- Local: hand-offs act at once; what Core searches on the box is the head's own content, so
  `play_music` searches Rhythmbox; the box's mic is the user's.
- Remote: hand-offs are offered, a button each; acts on the same content carry what Core found,
  acts on the head's own content emit a search URI; the box's mic is someone else's room, so no
  dictation. Every "no" in *Decided* above follows from it.

Locality is necessary, not sufficient: a tool still needs what the box has, Thunderbird's profile
or a Rhythmbox the session bus can start, as Core checks today. The derivation lives in one place,
so if a capability ever stops following from locality (a native iOS app that searches the phone's
own library, say), that place grows into capabilities a head declares one by one.

### Music on the phone

What the phone's translation of `puri:music` could be, none of it tried on a device:

- **Apple Music's search link.** A `music.apple.com` link opens the Music app from Safari, as a
  Universal Link, and the same link with `music://` for `https://` opens an album, a playlist, a
  song or an artist straight in the app (a link shortener's guide, not Apple). Each needs its
  catalog id, which only Apple's search knows: a service the agent would ask, telling Apple what
  the user wants to hear. A `music.apple.com/…/search?term=` link exists; whether it opens the
  app's search or the web player is unconfirmed (an Apple Community thread asks it, unread: the
  site failed), and the user would tap play there. Apple's developer forum says a link reaches
  the library, and no deeper.
- **An iOS Shortcut.** Apple's Shortcuts guide documents
  `shortcuts://run-shortcut?name=…&input=text&text=…`, usable "anywhere a URL can be used", a web
  browser included. The Find Music action filters the library by artist, album, genre and more,
  and Play Music plays what it found (Matthew Cassinelli's action reference); in iOS 13 it found
  only music added to the library (MacStories). So a shortcut the user installs once could find
  the music in their own library and play it: the search stays on the phone, it really plays,
  and nothing leaves through Puri. The nearest to Desktop (`Q_music_shortcut`). The guide's
  `x-callback-url` form even hands the shortcut's text output to an `x-success` URL as `result`:
  Puri Web could serve that URL and learn played or the candidates, as `D_music` wants. A guess:
  that URL would open in Safari, whose cookies aren't the home-screen app's, so the gate would
  ask for the password.
- **MusicKit JS**, Apple's own JavaScript: dropped (owner, 2026-12-09), kept as `R_musickit_js`.
  It plays in the page, not the Music app; its developer token needs a paid Apple Developer
  Program membership, every user's or the owner's re-signed twice a year; Apple's script would
  run in the page that shows the mail; and the audio stops when the phone locks. Its library
  search, the candidates `D_music` wants, is the one thing a link lacks.
- **Spotify**, its own catalog and its own `spotify:` links; later, if at all.

Core's side is cheap, a URI from `D_music`'s names and no library to search; the phone's
translation is `Q_phone_music`, to check on a device like the mail hand-offs.

## Settled on an iPad, once v1 runs

The web was searched for these (2026-12-09); what is left only a device settles, so they wait for
Puri Web v1. An iPad settles all of them, having the phone's Mail, Calendar, Music and Shortcuts;
a Mac's Safari hands each to the Mac's own apps instead.

- `Q_phone_music`: Apple Music's translation, the search link or a Shortcut (*Music on the
  phone*). On the iPad: does `music.apple.com/…/search?term=` open the app's search, and does it
  under `music://`?
- `Q_music_shortcut`: the shortcut's parts are documented (*Music on the phone*). On the iPad:
  does Safari ask "Open in Shortcuts?" on every tap, from a home-screen app too; do Find Music's
  filters match `D_music`'s names as Rhythmbox's search does; what does installing it from an
  iCloud link cost the user?
- `Q_ios_ics`: Safari shows an `.ics` as a preview with "Add All", then a calendar picker (a
  developer's forum report, 2025): in Safari, the user picks the calendar. On the iPad: the
  home-screen app, where one unanswered report has a PWA's "add to Apple Calendar" do nothing,
  its library blaming "dynamic generation of ics files", likely a `blob:` or `data:` URL.
- `Q_ios_reply`: does iOS Mail thread a `mailto:` reply? Nothing says it keeps `In-Reply-To` or
  `References`, and a developer reports it drops the parent's `References` from replies it
  writes itself; expect threading by the `Re:` subject at most.
- `Q_mailto_length`: Apple gives no limit, and the guides disagree, 2,000 to 30,000 characters,
  one site saying both. iOS 14.6's Mail turned `%0D%0A` into a literal `<BR>`, fixed in iOS 15 by
  developers' reports. On the iPad: a long body with line breaks.

## Implementation plan (owner, 2026-12-10)

Five steps, the first in two parts; each leaves the gate green and Desktop as it was.

### Step 1: Puri Web reads and asks

Done when an iPad, through `tailscale serve` and the password, lists the conversations, opens
one, asks, watches the answer stream, cancels, answers a Confirmation, starts and deletes a
conversation, and converges after sleeping: on the real Core, with everything that acts on the
box's desktop off. It tests what the idea leans on: Web names Protocol alone, Protocol's events
map one-to-one onto SSE upserts, subscribe-then-snapshot holds without pikuri-webui's
`BigAppLock`, and the markup translates.

**1a, Protocol and Core only**, mergeable before any web code:

1. `Protocol::Markup`: the vocabulary as data, each tag with the attributes it takes, and
   `escape`; `Prose`, `Table`, `ToolLine` and `Map` cite it. Its spec runs `ReplyRenderer` over
   Markdown with headings, lists, tables, footnotes, links, raw HTML and images, and
   `ToolWording`'s lines and the places' notes, streamed too, and finds no tag outside it.
2. A head that declares only local or remote, handed to `PikuriCore.from_config` by each `exe/`;
   `call(uri, title)` waits for step 2. Remote derives, in one place: no `Music::Rhythmbox.find`,
   no transcriber, and the Thunderbird extension with `allow_compose_mail: false,
   allow_create_calendar_event: false`, reading kept. That is option A until step 3 (owner,
   2026-12-10). The prompt fragments follow from what is wired; check that pikuri-thunderbird's
   own drops drafting with the flags.

**1b, Web:**

3. Gemfile: `sinatra`, `puma`, `rackup`, `erubi`, and `rack-test` for the specs. Puma compiles a
   C extension; `ruby-dev` and `build-essential` are in `Setup::Packages::LIST` already.
4. `[web]`: `bind` (127.0.0.1), `port`, and the required `password` (*Decided*).
5. `lib/puri/web/`, pikuri-webui's pieces where it has them:
   - the markup translator, its spec mapping every tag of the vocabulary; an `<a href>` kept for
     http(s) only, with `rel="noopener noreferrer"`;
   - an HTML fragment per block: `Prose` in `pre-wrap`, `Code`, `Table`, `ToolLine`, `Notice`, a
     `Confirmation`'s two buttons, a `Map`'s pins as Apple Maps buttons from each `Pin`'s
     coordinate and name, a route as one;
   - the `Broadcaster`: the listener round-trips each event (`Protocol.round_trip`), renders it
     once and pushes it to its conversation's tabs; `ConversationsChanged` goes to every tab, the
     sidebar rendered once and the page's JS marking its own row;
   - the `Gate`, its cookie `Secure` by `X-Forwarded-Proto` from loopback only;
   - the Sinatra `App`, given a `Protocol::Backend` and nothing else: `GET /`, `/c/:id`,
     `/events?conversation=` (subscribe, `load_conversation` as the snapshot, drain), `POST /ask`,
     `/cancel`, `/answer`, `/delete`; CSP `default-src 'self'`; a post from another Origin a 403,
     since a browser re-sends a cached password with another site's post;
   - views and `public/` outside `lib/`, where Zeitwerk would take a folder for a namespace: the
     40rem shell, `transcript.js`'s upsert by id, the `EventSource`, the composer, buttons by
     `fetch`, and the manifest and `apple-touch-icon` from day one.
6. `exe/puri-web`: the config, Puma's listener bound, then Core, or `--dummy`'s
   `Puri::Dummy::Backend`, which loads without GTK already; Puma's `:stop` hook closes the
   broadcaster, then `core.close`; a warning on a non-loopback `bind`; a failure to stderr.
7. Specs: `spec/boundaries_spec.rb`'s fourth namespace, Web naming no GTK, Pikuri, Core or
   Desktop, none of them naming Web, and the no-GTK load taking Web too; rack-test on the dummy
   for the gate, the CSP, a rendered transcript and an ask's frames; pikuri-webui's
   `client_contract_spec.rb`. By hand: `exe/puri-web --dummy` at an iPhone's size in Playwright.
8. Docs, the least: `AGENTS.md`'s module map, invariant and commands, and the `D_` for a process
   of its own on a TCP port (*Graduates into*).

### Then

- **Step 2, the head upstream: built (2026-12-10).** pikuri-thunderbird's outbound tools hand a
  `Handoff::Mail` or `Handoff::Event` to a `Handoff` (`pikuri:D_thunderbird_handoff`), whose
  default opens Thunderbird as before; a host's answers `opens_thunderbird?` false, the tools then
  describe and report the draft as offered, and what it returns becomes the result's `extra`.
  Where it differs from the plan: Desktop's head is pikuri's default acting on the draft, not Core
  parsing a URI back into one, so there is no round trip, no profile for Core to find, and
  Desktop's path is today's; and no `Core::Head#call(uri, title)`, since Puri Web's head has
  nothing to call, its button drawn from the saved URI. Music (step 4) may still want the call.
- **Step 3, hand-offs on the phone, B: built (2026-12-10), the iPad left.** `Protocol::Handoff`,
  the vocabulary in its doc comment; `Core::Handoff::OFFER` saves the URI in `extra['handoff']`,
  and `TurnListener`, and `Replay` under a remote head, draw the button under its tool line,
  titled from the URI as it is drawn, live and replayed alike; the line reads "✉ Drafted a mail",
  never "opened in Thunderbird". Web links a `mailto:` as is and a `puri:event` to a gated
  `GET /event.ics?uri=…`, written by `Backend#event_file` with pikuri's `IcsEvent`.
  `exe/puri-web --dummy` drafts one of each when asked to "draft": the iPad session's test page,
  for `Q_ios_reply`, `Q_ios_ics` and `Q_mailto_length`. Left for their answers: no cap yet on a
  `mailto:`'s length; and if the home-screen app hands the `.ics` to Safari, which lacks its
  cookie, a signed URL in place of the gate.
- **Step 4, music on the phone**: `puri:music` under a remote head, the device-settings cookie,
  Apple Music's translation by `Q_phone_music` and `Q_music_shortcut`.
- **Step 5, shipped**: *Graduates into*'s docs, the promise's clause, and the idea graduated.

## v2

- **QR pairing.** A per-device token instead of the password, revocable one device at a time. The
  box has no Puri Desktop to show the code, so `puri-web` prints it into its tmux pane
  (`qrencode` is in apt), or a phone already logged in shows one for the next.
- **Leaflet**, one file vendored under `public/`, once the places side by side are missed, on an
  iPad first; one finger scrolls the answer, two pan the map. Its tiles come through Puri Web, a
  gated route with a cache, never from the tile server to the phone: OpenStreetMap then sees
  Puri's User-Agent and the box's address, as from Desktop and as its terms want, never the
  phone's address or a Referer naming the tailnet host, and the CSP stays `default-src 'self'`.

## Graduates into

- A `D_` for the head: why a URI and a title, why B over A and C to E, why Desktop's head is
  Core's; pikuri-thunderbird's own, for its seam.
- Protocol: the hand-off block's doc comment, and the vocabulary, each scheme with every
  parameter it takes; the head in `design/architecture.md`'s wiring.
- A `D_` entry: why Protocol carries its own markup rather than Markdown.
- Pikuri: `extra` on `Tool::Result`, `Event::ToolResult` and `History::Message`, its rules in
  their doc comments, and a `D_` of pikuri's own for why a Hash beside `summary`. `Replay`'s doc
  comment: a hand-off's button from `extra['handoff']`.
- What Safari does with a `mailto:`, an `.ics` and an app's link, once checked on a device: an
  `R_` entry.
- `docs/install.html` and `README.md`: Puri Web's section, tmux or systemd, `tailscale serve`,
  the password, and what `bind` exposes.
