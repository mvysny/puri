# Puri Web: a second client, for the phone and the iPad

Goal: the same Core, served as a web page to an iPhone or an iPad, from an always-on box at home.
Protocol was drawn as the divider so that a second client would swap only the connection
(`D_one_process`); this is the second client, and where that discipline pays for itself. The
shape is pikuri-webui's: Sinatra on Puma, one SSE stream, HTML rendered on the server, JavaScript
written by hand with no build step.

## Decided (owner, 2026-12-09)

- **A process of its own, `exe/puri-web`**: Core, Protocol and Web, no GTK. `D_one_process` is
  about Puri Desktop, the resident app behind the hotkey, and stays so.
- **The box is a real GNOME session**, the same environment Desktop runs in. The user logs in at
  the desktop or over ssh, runs a `./startup` script that opens tmux with a `puri-web` tab and
  whatever else, locks the session and leaves. systemd works too; tmux is the owner's lean.
- **No single-instance check.** A second `puri-web` fails on the occupied port. Two Cores on one
  account are the user's to avoid.
- **127.0.0.1 by default; `tailscale serve` wraps it in HTTPS** and carries it to the tailnet.
  `bind` can change, and the user is told what that exposes.
- **A password; the phone keeps a cookie.** QR pairing is v2.
- **No dictation, and no whisper process at all**: the iOS keyboard dictates.
- **No Rhythmbox**: `play_music` is off. Music would play in a locked room.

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
- **Pango to HTML** is a translator in Web, not a Protocol change. Core's whole vocabulary today is
  `<b> <i> <s> <sup> <tt>`, its own credit `<a href>` and `<span alpha|size>`, and every character
  the model wrote is escaped already. A whitelist maps those tags and escapes anything else; the
  `•` bullets are text, so CSS's `white-space: pre-wrap`. A spec pins `ReplyRenderer`'s tags
  against the translator's list, so a new tag in Core fails a spec rather than a page.
- Each event is rendered once, before the fan-out, never per tab.
- A phone that sleeps loses its `EventSource`, which reconnects on wake; a snapshot on every
  connect makes that free.

## Process and lifecycle

- Order at start: the config (`[web]` holds the port), then **bind the port**, then build Core. A
  second instance fails in milliseconds, before it starts a second `llama-server`.
- Core builds without GTK already; `spec/boundaries_spec.rb` loads it so.
- Puri Desktop on the same account is the case the port doesn't catch: two Cores, two models in
  VRAM, one conversations folder, the last save wins. So the box gets no `rake install`, neither
  the shortcut nor `AUTOSTART=1`, and the guide says why.
- SIGINT or SIGTERM stops Puma, then `core.close`, which stops `llama-server`. pikuri-webui learnt
  that Puma's graceful wait never ends while SSE streams are parked: close the broadcaster in
  Puma's `:stop` hook (its `D_shutdown_on_state_stop`).
- A failure to start goes to stderr, into the tmux pane the user just started it from. This is a
  terminal, where the promises say "never a terminal" (*Easy, the Apple way*): Puri Web is the
  owner-of-a-box's setup, and the promise needs a clause saying so.
- Core must learn that it serves the web: no `play_music`, no dictation, other hand-offs. The
  composition root hands Core its head (below); the config describes the user's machine, not the
  client.

## Security

- On loopback, every user and program on the box reaches the port; the password gates it.
  `D_one_process` rejects a TCP port for exactly that reason, which the password and tailscale
  answer for Web, and a `D_` entry has to say so.
- Changing `bind` puts mail, calendar and documents on the network, unencrypted unless something
  wraps it: Puri Web warns at start on any non-loopback address, and the guide says why.
- What `tailscale serve` does and doesn't do is `R_tailscale_serve`'s. It checks no password of
  its own, so ours is the gate beyond the tailnet's policy; its `Tailscale-User-Login` header is no
  substitute, since any program on the box can send one to the loopback port. It sets no timeout,
  so an SSE stream lives as long as the tab. It strips a mount's path, so a page under `/puri`
  must use relative URLs, or Puri Web gets a serve port of its own at `/`.
- Behind `tailscale serve` the browser sees HTTPS and Puma sees HTTP: the cookie must still be
  `Secure`, so trust `X-Forwarded-Proto` from loopback only.
- **Exfiltration.** A browser fetches whatever an `<img>` names, which a Pango label never did. A
  CSP of `default-src 'self'`, with the map's tile host as its one exception, and a translator
  that has no `<img>` to emit. The page loads nothing from other sites, as `docs/` doesn't.

## The hand-offs: Puri Web opens no desktop app

This is the fundamental difference from Desktop. Each Thunderbird hand-off ends in a window on a
locked screen in another room:

- `thunderbird_mail_compose` launches a `mailto:` URI into a compose window;
- `thunderbird_mail_reply` stages an `X-Unsent` `.eml` and opens it as a threaded draft, because
  a `mailto:` can't carry `References` (`mail_reply.rb`, "Why a staged draft");
- `thunderbird_calendar_create` stages an `.ics` and opens Thunderbird's import wizard, where the
  user picks the calendar: a local one stays on the machine, a CalDAV one syncs out, so that pick
  is the egress choice.

All three go through one seam, `Launcher#launch(arg)`, with the draft already built as data. But
swapping the launcher alone would lie to the model: each tool's result tells it "Opened
Thunderbird's…". So the seam belongs upstream, a hand-off strategy in pikuri-thunderbird whose
result words what really happened, never patched around here.

The options:

- **A. No hand-offs in Puri Web.** The extension without `allow_compose_mail` and
  `allow_create_calendar_event`, and a prompt fragment saying drafts wait for the desktop.
  Cheapest and honest; it drops what a phone is most asked for, "tell Mira Thursday works".
- **B. Hand off to the phone.** The draft becomes a block, a Protocol type of its own, which the
  page shows with one button: the `mailto:` opens iOS Mail's compose sheet; an `.ics` Puri Web
  serves opens iOS's add-event sheet. The user's tap is the commit, so the trifecta stays broken
  the way `D_send_in_thunderbird` breaks it: checked and sent in the app that sends. What's lost:
  the phone's Mail needs the account, and its From may differ; a threaded reply, unless iOS opens
  the `.eml` as a draft (`Q_ios_eml`); the calendar pick moves to iOS (`Q_ios_ics`).
- **C. Send from the box, behind a Confirmation.** A real SMTP send or CalDAV write once the
  user taps approve. It reverses `D_send_in_thunderbird`, which gave the model no send so that not
  even a bug in Puri's own confirmation can send, and it needs Thunderbird's credentials, kept in
  NSS-encrypted `logins.json` or as OAuth tokens.
- **D. Into the account's Drafts folder.** An IMAP `APPEND`; the phone's Mail shows the draft,
  threaded and from the right identity, and the user sends it there. Credentials as in C, though
  nothing is sent. An event has no draft to put anywhere.
- **E. Park it for the desktop.** The hand-off opens when the user is back at the box. Keeps
  `D_send_in_thunderbird` whole and is useless from a phone.

My lean: B, through the head below; the event and the new mail first, since both are data
already; the reply waits on `Q_ios_eml`.

## The head: what a tool asks of the device the user is at

The owner's proposal (2026-12-09): when a tool wants to act on the user's side, it asks the head,
the client in front of the user, what to do. The Thunderbird tools ask it to open a `mailto:`; a
music tool could ask for an Apple Music link. How it might be shaped:

- **Core holds the head, and knows it when the agent is built.** A tool's description and its
  prompt fragment tell the model what it can offer, and its result tells the model what happened,
  so what the head can do is fixed per process: `exe/puri` and `exe/puri-web` each hand Core
  theirs. Two heads: *launch here*, today's `Launcher`, since Desktop's
  Core runs on the machine the user sits at; and *offer it*, Puri Web's, which turns the
  hand-off into a block.
- **Core to the head is a block, not a call.** Protocol's methods go from client to Core, and
  only events come back. And a block is what a phone needs anyway:
  - Safari opens `mailto:` or another app only from a tap; a navigation from a script is
    blocked or asks first (Safari 15's release note, quoted second-hand, and developer reports;
    not checked on a device). So the page shows a button.
  - The tap is the commit, which `D_send_in_thunderbird` wants anyway.
  - A block arrives with the snapshot after the phone slept; an event fired meanwhile is lost.
  - It stays in the transcript, to tap again.
- **What the block carries is a URI**, plus the line above the button and the button's word,
  both worded by Core: a `mailto:`, an `https:` link the phone hands to an app (Apple's
  `music.apple.com` and `maps.apple.com` are such links), or a file Puri Web serves, the `.ics`.
  The phone's OS picks the app. The other shape, actions with meaning (`compose_mail(draft)`,
  `add_event(event)`, `play(query)`) that each head maps to its platform, would put platform
  knowledge in the heads, and Desktop couldn't even stage a draft for Thunderbird without naming
  pikuri. A URI keeps the head drawing only (`Q_head_vocabulary`).
- **The seam is upstream**: pikuri-thunderbird's tools take the head in place of the
  `Launcher`, and word their result from what the head did. Once a second tool asks the same
  (music, maps), the head's interface could graduate into pikuri itself.
- A map pin is already asked of the head, on Desktop's side: `MapsLauncher` opens GNOME Maps.
  On a phone the same pin could link to `maps.apple.com` from its coordinates, Web's choice, as
  Desktop's is.

**Music on the phone** (`Q_phone_music`), from a quick search, none of it tried on a device:

- A `music.apple.com` link opens the Music app from Safari, as a Universal Link (third-party
  guides); `music://` is said to as well.
- An album or a song needs its catalog id, which only Apple's search knows: a new service the
  agent would ask, telling Apple what the user wants to hear. A `music.apple.com/…/search?term=`
  link exists, and whether it opens the app's search or the web player is unconfirmed.
- Apple's own developer forum says a link reaches the library, and no deeper.
- And it is another library: Rhythmbox plays the box's files, Apple Music a subscription
  catalog, Spotify its own (`spotify:` URIs). The phone's music app is the user's choice, so a
  music head needs to be told which.

So music stays off in v1, as decided; the head leaves room for it.

## Open questions

- `Q_handoff`: A to E above, or a mix per tool.
- `Q_one_shape`: should Desktop's head offer the block too, its button launching Thunderbird?
  One path in Core, and one more click on the desktop, where today the window opens unasked.
- `Q_head_vocabulary`: a URI, or actions with meaning? My lean: a URI.
- `Q_replay_handoff`: a saved conversation is replayed from its tool calls. A mail's or an
  event's button can be rebuilt from the call's arguments; a reply's draft needs the original
  mail again. Or a replayed hand-off shows no button.
- `Q_phone_music`: Apple Music, Spotify, both, or none; and the search it needs.
- `Q_ios_ics`: does Safari open a served `.ics` as an add-event sheet, from a home-screen web app
  too, and does that sheet let the user pick the calendar? Not checked.
- `Q_ios_eml`: does an `X-Unsent` `.eml` open as an editable draft in iOS Mail, or only in Quick
  Look? Not checked.
- `Q_mailto_length`: how long a body does iOS Mail take through a `mailto:`?
- `Q_maps`: the `Map` block on a phone. Leaflet, one file, vendored under `public/`, or the pins
  as a list of openstreetmap.org links in v1.
- `Q_home_screen_cookie`: does a web app added to the home screen share Safari's cookies, or log
  in once more? Not checked.
- `Q_unix_socket`: can `tailscale serve` proxy to a Unix socket under `$XDG_RUNTIME_DIR`? Then
  the port, and with it every other local user's reach, would vanish. Not checked.

## v2

- **QR pairing.** A per-device token instead of the password, revocable one device at a time. The
  box has no Puri Desktop to show the code, so `puri-web` prints it into its tmux pane
  (`qrencode` is in apt), or a phone already logged in shows one for the next.

## Graduates into

- A `D_` entry: why a process of its own beside Desktop, and why a TCP port after all, on
  loopback, behind a password and tailscale. `D_one_process`'s "never a TCP port" gets scoped to
  Desktop's split.
- A `D_` for the hand-off answer and the head, or pikuri-thunderbird's own, wherever the seam
  lands; the hand-off block's doc comment in Protocol; the head in `design/architecture.md`'s
  wiring.
- What Safari does with a `mailto:`, an `.ics` and an app's link, once checked on a device: an
  `R_` entry.
- `design/architecture.md`: Web's wiring, `exe/puri-web`, the SSE flow.
- `AGENTS.md`: the module map (`lib/puri/web/`, `exe/puri-web`, the views and `public/`), the
  invariant "Web never names GTK, Pikuri, Core or Desktop", the promises' Puri Web clause, the
  commands.
- `docs/install.html` and `README.md`: Puri Web's section, tmux or systemd, `tailscale serve`,
  the password, and what `bind` exposes.
