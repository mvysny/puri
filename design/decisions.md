# Decisions

Why this project is the way it is and not otherwise — FAQ-shaped: each entry is a question and
its current answer. Rewrite the answer when it changes; delete the entry when nobody asks any
more. An entry is earned by what it would cost to reverse — half the code base — or by research
the next person would otherwise redo (cited as its `R_`). Not an entry: windows → panels
"because that's the trend", this red over that red, `get_foo` over `is_foo?`, the testing library,
the CI host, a version bump — a comment at the site of the choice, or nothing; nothing about
`design/` itself. Cite by slug, `D_<slug>`, never by position; `grep '^## D_' design/decisions.md`
is the index. The first entry is the ruler: every later one trims to its length — which is how
long this file gets, so keep it short. When you have written an entry, re-read it against the one
above, open the doc comments it touches and cut what they already say, then cut the fat.

---

## D_one_process — Why one Ruby process holding both Core and the GTK4 UI, rather than a backend daemon and a UI client?

Something is resident anyway: the agents, the saved conversations and the reminder timers (the model
itself runs in llama-server). And no Ruby UI starts fast enough on the hotkey — ~1.2 s
(`R_gtk4_binding_cost`) — so the UI stays resident too, hidden rather than closed, and a second
process would save only a hidden window's memory. The costs we carry: a crash in GTK or its binding
takes a running turn and the reminder timers down with it; pikuri's threads reach GTK only through
the main loop; trying a UI change restarts pikuri too. So it is drawn as two, and Protocol is kept
as the divider meticulously: Core and Desktop share no constants, and every value crosses as JSON,
so a split swaps only the connection. Only trouble with `ruby-gtk4` reopens the split
(`D_ruby_gtk4`); Protocol then rides the D-Bus session bus, never a TCP port, not even on loopback,
which every user and program on the machine can reach, where the session bus admits only the user's
own (*Private first*). Why not separate gems to hold the line: `gtk4` comes from apt, on the
default load path whatever a gemspec says, so gems enforce nothing; a grep spec and a GTK-free load
spec do. Packwerk would do the grep statically, but apt doesn't ship it.

## D_ruby_gtk4 — Why Ruby + GTK4 for the UI, with Vala as the fallback, rather than Python, the JVM or Flutter?

Ruby lives in Core's process and shares pikuri's code (`D_one_process`). Its measured start and
memory (`R_gtk4_binding_cost`) count only against an on-demand launch, which a resident process
never does; every other option adds a second language and IPC from day one to buy back exactly
those two. GTK4 gives any binding the headless Broadway + Playwright loop. Why not Python: the
leanest binding measured, but a tier-2 language for the owner and still a binding. Why not
Flutter: a GTK3 shell from a snap, no Broadway, and its strength, animation, aimed at a window
whose size Mutter controls. Why not Swing or Compose: XWayland, blurry under fractional scaling,
and tests on Xvfb. The fallback is the binding, not the numbers: `ruby-gtk4` is far less used
than PyGObject, so if it segfaults or misbehaves (widgets losing their Ruby object, signals
misfiring, a main loop starving pikuri's threads) and the cause is the binding, Desktop alone is
rewritten in Vala as its own process, Protocol over D-Bus, Core still Ruby: `valac` is in apt,
GTK4, libadwaita and GDBus are first-class, it starts like C, and no binding layer is left to go
wrong. That is why Desktop only draws — widgets and `BackendClient`, view state only, one plain
widget class per file, Markdown rendered in Core — so a rewrite has nothing to migrate.

## D_confirmation_answers — Why does a confirmation take four answers, told apart by gesture, rather than buttons alone?

The answer's type carries the meaning, the gesture picks the type, and the model never guesses
it from text. Update is `Approved`. Cancel is `Rejected`, with no reason: the model carries on
and stops by itself, saying so, as Siri does; a retry would only ask again, since the
confirmation is the safety, not the stop, and the other half of a two-part request can still
happen. Typed text and Enter is `Redirected`: the model follows the words and proposes again,
which asks again, the way Siri's row stays non-modal (`R_siri_popup`). Escape cancels the turn,
as it does everywhere. Desktop never decides which: the buttons call `answer`, and typed text
goes through `ask`, which Core takes as the redirect while a confirmation waits. Why Enter on an
empty entry does nothing and the buttons never take focus: a stray Enter must never press a red
button. The three results and their prompt wording are pikuri's `Confirmer` (pikuri#12), not
ours. The question names everything that matters, which calendar, which note, because Siri's
unconfirmed create picked the wrong calendar.

## D_send_in_thunderbird — Why does a mail leave from Thunderbird's compose window, opened by a button, rather than from Puri after a "Ready to send?", as Siri's does?

Siri holds a send tool: it shows the draft in Mail, asks "Ready to send?" as a question with no
buttons, and sends once the user types yes (`R_siri_popup`). A typed yes has to be read as one,
and Siri reads it loosely, "Sure, fire away" sending too: as a model reads, likely the model
whose context an injected mail shares. A button press reaches the
harness straight, as a type the model can neither forge nor misread, which is why Puri's
confirmations never take typed text as a yes (`D_confirmation_answers`). For mail Puri goes one
step further and gives the model no send at all (owner, 2026-11-26): `mail_compose` drafts, and
the Send button of Thunderbird's compose window is the only way the mail leaves, so not even a
bug in Puri's own confirmation can send it. The user checks it, recipients and all, in the app
that sends it, the one they already send from.

The draft waits under the answer as a button, which opens it (owner, 2026-12-29), where Puri opened
Thunderbird at once before. In a Flatpak there is no `thunderbird` to run, only the desktop's portal,
which may ask "Open With" first, so a window or a dialog would come up while the user does something
else, and a failure would come after the tool had answered. By the button there is a place for the
failure, another click tries again, and a saved conversation keeps its drafts. It costs a click a
draft. A checkout does the same, as GTK asks the portal there too, so an event goes to whichever
calendar app the user picks, not to Thunderbird by name. Puri doesn't check which app that is (owner,
2027-01-02): a Flatpak can't see the desktop's defaults, nor what the portal remembers of earlier picks. The
button names every recipient, Bcc included, before the draft leaves Puri, should that app hide a field.

## D_port_pikuri_web — Why host conversations through pikuri-conversations rather than our own store, or pikuri?

Puri is pikuri-web ported onto a backend that doesn't care what its frontend is, and both hosts
need the same hosting around pikuri's `Agent`: a turn per thread, mid-turn messages, cancel,
one folder per conversation, a titler, a throttle per server. Two copies drifted, so it lives
once, in the workshop's `pikuri-conversations`; pikuri itself stays the synchronous loop, since
none of it matters to one conversation alone. The folder format is the one both already wrote:
pikuri's `history.json` beside a `meta.json` envelope, where Puri adds `last_question` and
`asked_at`. Displaying a turn stays ours: blocks, Markdown, wording.

## D_own_prompts — Why write our own system prompts rather than use pikuri's as they are?

What an agent needs to be told differs per app and per model (a dense 4B and Ornith 1.5 are
different beasts), so pikuri's system prompts are examples, and Puri writes its own. The line is
the code: a prompt whose wording pikuri's code depends on stays pikuri's and is never reworded
here. That covers a tool's description, the Confirmer's answers, a cancelled call's repair text
and memory extraction. A model that needs one worded otherwise is a gap to fix upstream. pikuri's
fragments also carry instructions an agent does worse without, like `agent-loop.txt`'s tool-loop
hygiene, so our system prompt keeps every fragment our extensions bring. It drops or rewords one
only for a reason seen on the model in question.

## D_app_id — Why `io.github.mvysny.Puri` as the app id?

It names the D-Bus service, the desktop entry, the `.service` file and the command the shortcut
runs, so it is hard to change once installed. Reverse-DNS on the GitHub repo: Flathub accepts
`io.github.<user>.*`, verified through `mvysny.github.io`, and no longer accepts new
`com.github.*` ids. Why not Codeberg's `page.codeberg.*`: its Terms of Use §2.7, a July 2026
member vote, bar mostly-AI-written projects, and it goes down often.

## D_domain — Why `puri-ai.de` for the web page, rather than Puri's name alone?

"Puri" alone is a city in Odisha and a fried bread, so the domain carries a qualifier, as the
page's title does: read one way it's "Puri aide", the other "Puri AI". It is in every link to the
page, so it is hard to change once shared. Registered at Hetzner (owner, 2026-11-24), its zone on
Hetzner's DNS, the page GitHub Pages' from `docs/` through its `CNAME`. A `.de` asks no
residency: a holder abroad names an authorised recipient in Germany only when DENIC asks, and it
asks only when someone wants to serve papers in a dispute over the domain
([DENIC's terms](https://www.denic.de/en/domain-terms-and-conditions/) §3(4), read 2026-11-24 in
the English translation, which isn't binding).

## D_whole_reply — Why does Core re-send the whole `Reply` per delta, rather than only what changed?

Because the bytes are not the cost. A 10 KB reply crosses `Protocol.round_trip` in 0.05 ms,
0.1% of a core at 15 fps, and Desktop skips a part whose content is unchanged. What costs is
laying out the prose that changed (`R_label_layout_cost`), and a Protocol that sent finished
parts once wouldn't shrink it: merged prose made the open part the whole prose run so far. So
`ReplyStream` keeps the open block apart from the finished prose until the reply ends. Per
delta, one paragraph is laid out again, and a selection spans the tail once the reply is done.


## D_thinking_shown — Why show the model's thinking as a block that stays, collapsed, rather than "Thinking…" under the bar alone?

The starter model thinks 22–45 s before its first word (`R_model_eval`), and a bare "Thinking…"
that long reads as a stall. So each round of thinking is a `Thinking` block, its label counting
up while it streams, and it stays once done, "Thought for 14 s", one line until opened (owner,
2026-12-10). Shown only when opened, it would vanish under a reader who never looked, hang what
shows on each head's view state, and be gone after a restart. Open is view state, and sticky:
whoever opens one wants the next one open too.

## D_own_config — Why Puri's own required `config.json`, one file, rather than pikuri's shared TOML, or layers under `/etc/xdg`?

pikuri-tui and pikuri-web share `~/.config/pikuri/config.toml`, so each must accept every table
the other writes, and a key one shell adds must never stop the other starting. Puri wants none
of that: its own `~/.config/puri/config.json` holds only what Puri reads, and a key it doesn't
know is an error. JSON, as the settings window writes it (owner, 2026-12-29):
Ruby reads and writes it with no gem, and the comments TOML
allows would not survive a program's rewrite, so the window and the install guide explain the
entries instead. It
stays a plain file to edit by hand, each feature on a line that can be deleted. No layers: a window
couldn't say which one a value came from. No connection has a default: a
built-in model tag would be a second, invisible place one comes from, so the first start writes the
example, `docs/config.json`, and reads that. The model menu's names are made from the model ids, since a
name of the user's own would be one more thing to fill in.

## D_settings_window — Why one settings window with "Apply and restart", and the checks inside Puri, rather than settings that apply at once, or a doctor in a terminal?

So that a user needs no terminal for Puri itself (owner, 2026-12-29); the promise of one main window
went for it. Every agent, the throttle and the mic are built from a config read once, so a setting
that applied at once would need a path of its own through each. A restart takes seconds and has
one path; its price is an answer cut off, which the button says beforehand. Apply runs `Config`'s own checks
and shows every mistake at once, worded for someone who never saw the file's keys; it asks no server,
which may just be off. The doctor's checks are data, so the first screen, the setting each is about
and `bin/setup` show the same ones, and Desktop still only draws. They have a backend apart from
Core's, as they are needed most when a broken config leaves no Core. While something needs the user
the popup says so in one line, rather than the first screen opening in its place: a calendar without
its copy may be how they want it.

A server's id is Puri's, never shown, so editing an address can't orphan a model; only a delete can. "Thinking" is always sent, true or false, as each model's own default differs. The sampling
numbers aren't shown: the window keeps the ones a file has, and drops them with the model they were for.

## D_titler_model — Why title on the main model with thinking off, after the first answer, rather than on a small model or beside it?

One model stays loaded, and the small instruct models pikuri-web tried failed the job: they
titled in the wrong language, or obeyed the opener instead of naming it. Thinking off makes the
main model cheap enough (`R_llama_server_titles`), so Core makes the titles' connection from
the first model, the same but for its thinking, and the config has no entry for it (owner, 2026-12-29). The Titler's caps and `</think>` strip stay, since a
server can accept that parameter and ignore it. The title is asked once the first turn has ended:
beside it, on a one-slot server, the title wins the permit and the answer waits about a second
for it. The cost is a "New conversation" row until the answer is in. Why no slot is pinned:
pinning the turn lost its cached prefix.

## D_model_resident — Why keep the model loaded all day, rather than unloading it while Puri sits idle?

An unload costs little in itself: a reload takes 2–4 s on the owner's 890M, even Ornith's 22 GB
(`R_llama_server_reload`), and 3–4.5 s on a CPU alone (`R_llama_server_cpu`). What goes with it is
the prompt cache, and Puri's prefix, some 10K tokens of tools and system prompt, then prefills
again before the first token: 16 s on Qwen 3.5 4B, 32 s on Ornith, over three minutes on a CPU
alone, against under half a second cached. Every first question after an idle spell would wait
that long, so nothing unloads the model: no `--sleep-idle-seconds`, no router idling (owner,
2026-11-25). The price is the memory it holds all day; a game is the time to give it back, by
stopping the server.

## D_search_engines — Why Brave or Exa with page text, no DuckDuckGo, and no confirmation per search?

*Search, never fetch* leaves the agent the snippets, and snippets alone rarely answer. Brave and
Exa return each result's page text from their own index, which `web_read_cached` reads by handle
with no request of its own, so the agent reads whole pages and still opens no URL. DuckDuckGo
returns no page text, so it is refused rather than mixed in, where half the results would read
and half not. Without a Brave or Exa key Puri still starts, logs an error and has no web tools,
and its system prompt says so. No search asks first (owner, 2026-11-15): Siri never asks.
Revisited when Thunderbird's mail and calendar joined (owner, 2026-11-16), and kept: a query can
now quote the user's mail, but it lands in Brave's or Exa's logs, where no attacker reads it back
(egress `:tool_vouched`), and that privacy cost is accepted. `Web::Search.build(confirmer:)` is
there if it isn't any more.

## D_documents — Why does Puri write notes unasked, and search through the desktop's file index rather than an index of its own?

The documents are pikuri's secretary's (`book/secretary.md` there), with one cut undone: the
secretary confirms each write with its diff, and Puri doesn't (owner, 2026-11-17). The folder is
the gate: writes land only in `Notes/`, and each write's line names its file for the user to open.
That leaves the secretary's stored injection open, a mail planting a note a later conversation
trusts; the prompt still says to quote a stranger, never to write as the user, and a confirmation
with a readable diff waits for v2.

Search is pikuri-fileindex's `fileindex_search` over GNOME's localsearch, or recoll (owner,
2026-11-17), as Siri searches through the OS's index rather than one of its own
(`R_siri_spotlight`). It costs no embedder, no reranker, no Qdrant, no extractors' container and no
hours of first indexing, and the index has already extracted PDFs' and office files' text, under
the desktop's own sandbox. The price is keyword recall, where Spotlight's index searches by meaning
too: the index knows no synonym and no other language, so the prompt has the model list them in one
query, which a file matches by any of its words. And the index reads only what the desktop's
extractors do: Ubuntu's localsearch reads no DOCX, ODF or EPUB without
`localsearch-extractor-office`, which it only suggests, so the install guide installs it. The index
often covers the whole home, but the tools' roots are the documents folder alone (owner, 2026-11-18): the
reach of `read` and `glob`, so the folder is the gate for search too, and an index that lacks the
folder doesn't count as ready. A file elsewhere in the home is out of reach, even when the user
asks for it. The legs are private and hard untrusted, since the agent quotes mail into `Notes/`.

## D_extractors — Why convert office files and PDFs in a container where podman or docker is, read only PDFs, in-process, where neither is, and bring pandoc in a Flatpak?

Files outside the index reach the agent too: a mail's attachment, a page the search engine
returned, a file read by path. Their bytes are a stranger's, and pandoc, markitdown and poppler
are native parsers, so pikuri-extractors runs them in a one-shot container with no network, no
mounts (owner, 2026-11-17). Without a runtime it would fall back to the same parsers unsandboxed on
the host; we register pikuri-pdf instead: pure Ruby, so a hostile PDF only burns CPU, and an
office file stays unread, its text still in the desktop index for the documents folder
(`D_documents`). Never both: pikuri-pdf goes first in the registry and would take every PDF out of
the sandbox. The price: a docker whose daemon doesn't answer still takes the container's place, and
pikuri-extractors then falls back to the host's parsers after all; podman, picked first, has no
daemon to be down.

A Flatpak can't start a container, so there Puri brings pandoc (owner, 2026-12-31), and
`flatpak/convert.sh` runs it in a sandbox inside Puri's own: no network, no home, a `/tmp` of its own, with
limits on time and memory. pandoc alone, as it reads XLSX and PPTX itself since 3.8.3, where the
container's markitdown would bring a whole Python tree. PDFs are pikuri-pdf's there, so both are
registered: no PDF is taken out of a sandbox, as pandoc reads none. The price is 176 MB on disk, and
the old `.xls`, which only markitdown reads. And quitting Puri doesn't end a conversion under way: it runs
on to its end, for 4 minutes and with 1.2 GB of memory at most.

## D_places — Why place and route tools of Puri's own, on OpenStreetMap's public services, rather than asking GNOME Maps, or waiting for pikuri?

GNOME Maps answers no queries (`R_gnome_maps`), so Puri asks the services Maps itself asks: Photon
finds a place by name, Nominatim what's nearby by kind and its opening hours, which Photon can't,
and FOSSGIS's OSRM the drive, every hit's in one `table` request (`R_osm_services`). They are free,
keyless, and their terms are met: Puri's User-Agent with the repository as contact (owner,
2026-11-21), a request a second per host, answers cached. Not self-hosted, and no leave-by times
from the calendar (owner, 2026-11-21). Each place found is numbered, `[3]`, up through the conversation, and `route` takes a number, an
address or coordinates: a small model copies a number where it slips on ten digits of an OSM id
or four of coordinates, and each end comes back as "name (category), address", so a wrong match
shows. No `home` keyword: the model passes the address it keeps in `Notes/PURI.md`, which it asks
for when it isn't there. Where a search starts gets no number, or its first hit would be 2; and an
address stays an address, though Photon answers it with a business in the house (`R_osm_services`).
The numbers and each call's map are saved in `meta.json`, so both outlive a restart.

## D_place_map — Why a map under the answer with clickable pins and nothing else, rather than Siri's buttons and rows?

Siri draws a map under a place answer, a Directions button and a row per place (`R_siri_maps`);
Puri keeps the map alone (owner, 2026-11-21). It is libshumate, GNOME Maps' own widget, from apt
like Adw (`R_shumate`). Rows would repeat the answer, which names each place by its pin's number; a
car button would have to ask the model for the route, half a minute a click
(`R_llama_server_turns`); Linux can't call. A pin opens its place's openstreetmap.org URL in GNOME
Maps, which shows the place itself, or in the browser without Maps: the human's click, so *Search,
never fetch* holds. Over the map the wheel zooms and a drag pans, as in any map, never scrolling the
answer or moving the window (owner, 2026-11-21); the price is a wheel scrolling the answer that
stops once the map reaches the pointer. Tiles load on view with no click, the same class of egress
as a search's query; OSM's terms want Puri's User-Agent, the attribution on the map, and the tile
server a setting, hence `tiles` under `maps`, which turns the feature on. Where the search started is a dot, named under the map, and dark: a blue one is every
map's "you are here". No photo: OSM rarely has one,
and its URL would be a stranger's to fetch.

## D_weather — Why a weather tool of Puri's own, on Open-Meteo, its credit on the tool line, rather than MET Norway, or a card?

Open-Meteo is free, keyless and asks for no User-Agent; MET Norway, as solid, wants one naming a
version Puri lacks (owner, 2026-11-22; `R_open_meteo`). It needs `maps`: Photon finds the place, a
street address included, which Open-Meteo's GeoNames can't, and `Places::Ends` numbers it for
`route`. Only the point leaves for Open-Meteo, rounded to 0.01°. Dates are the model's only by
choice: no dates gives a week, a line a day with its weekday, so "this weekend" is a line to read,
not sums a small model slips on; the description names the last date, today + 14, as the sixteenth
day comes back empty. Text only, no card (owner). Open-Meteo's terms want a link beside its data,
which in a desktop window CC BY alone doesn't (`R_open_meteo`); the tool line carries it, "Weather
from Open-Meteo" linked (owner), costing a `markup` on `ToolLine` rather than a widget. Units are
GNOME's `org.gnome.GWeather4` (owner), so Puri says what GNOME Weather says.

## D_music — Why play music in Rhythmbox alone, over its D-Bus, rather than in the default player, or in Puri itself?

No standard can ask "the default player" for an artist, and GNOME Music can't be handed a track
(`R_gnome_music_mpris`). Handing any player a shuffled `.m3u` works only where it plays a file it
is given, Rhythmbox imports one as a playlist instead, and localsearch misses every tag but MP3's;
Puri playing it itself would make Puri a music player, the music dying with it. Rhythmbox is the owner's player (owner, 2026-11-21), and its D-Bus does it all
(`R_rhythmbox_dbus`): the library the owner sees, in every format it reads, a play queue, MPRIS.
One `play_music(artist:, album:, song:, genre:)`, the model sorting a name into its kind (owner):
names only, never a URI, which would let a mail's "play https://…" make the player fetch. A name
matches case-folded and exactly; anything else comes back as candidates, never played. "My
favourite music" is a line of the memory, `Notes/PURI.md`, as the home address is. An artist
or a genre clears the queue (owner) and fills it with fresh shuffles cut at a day: the owner wants
it endless, the queue never loops, and a listener refilling it couldn't tell it running dry from
the user picking other music. An album plays in order once, a song alone. No confirmation: no
outbound leg, and a pause undoes it. Rhythmbox's window opens or rises, so the music shows even
with the sound off (owner). No pause or next tool: the media keys and GNOME's widget have them
(owner). It talks ruby-dbus, since Core must not load GLib.

## D_dictation — Why a mic of Puri's own, on the user's whisper-server through RubyLLM, rather than Myna's key, or pikuri?

The desktop's dictation key (Myna, `ibus-speech-to-text`) types into Puri already, but no app can
start it from a mic of its own (`R_dictation_tools`), so that mic is ours. The user owns the
server, the model and the language, whisper.cpp in podman (`R_whisper_server`); Puri records and
posts OpenAI's shape, so a bigger model or a hosted server, an explicit opt-in, changes nothing
here. One clip per press, like Myna: phrases at each pause would each pay the encoder's 7 s floor,
and a clip under 0.5 s isn't sent at all. The request goes through a RubyLLM context of Core's own
(owner, 2026-11-21): a URL and a key share nothing of a chat's transport, and pikuri has no
transcriber; should it grow one, Puri moves. `dictation`
names its URL, not one of `servers`, which are chat servers, throttled and slot-sized. The state shows
in a row under the entry, not the
turn's progress bar: the pill, where dictation mostly starts, hides the transcript, and a turn's
`Activity` is what Escape and the queue read. Hiding the window drops it: the mic never records
behind a hidden window.

## D_dictation_later — Why is dictation off until the user adds a server for it, rather than Puri running whisper-cli itself?

Puri did run `whisper-cli` itself, once per clip, and its setup downloaded the model. Both went (owner,
2026-12-29). Puri is of use without dictation, as it isn't without the chat model, so half a gigabyte
and two apt packages don't belong in the way of the first answer: the guide installs Puri, has the user
try it, then offers dictation (`docs/dictation.html`). Bundling whisper.cpp in the Flatpak would spare
the user no step, the model still being a download, and a sandboxed Puri can't start a container, so
whisper in podman means `whisper-server` by its URL. Then nothing is left for `whisper-cli`, which
Fedora doesn't even package. The mic shows only with a `dictation` entry: a mic that fails on the first
press is worse than none.

The price: the server holds 0.7 GB while it runs, where `whisper-cli` held nothing between clips, and it
has no key while letting any web page call it (`R_whisper_server`). Accepted, as such a page can have it
transcribe only what the page itself sends. In return a clip takes half the time (`R_whisper_cli`).

## D_model_server — Why does the user run the model server, rather than Puri?

Puri ran a `llama-server` of its own for a month, as its child, in podman or from apt, so that a new
user got answers with nothing to set up. It went (owner, 2026-12-29) because the model that came
with it wasn't worth staying on: Qwen 3.5 4B does the basic tasks and fails at others, translating
Finnish for one, and whoever wants the better model is best served by hardware of its own, where
Puri's child can't run. A server has a life apart from Puri's: image bumps, NVIDIA's driver, a
23 GB download, another machine. Puri owned all of that for the stage the user leaves first, and a
video can show what Puri does before anyone installs it. The price is the promise that Puri works
before the user configures anything, and a hosted model's key is now as short a way in as a local
one, so the local way has to stay easy.

Hence `docs/server.html`: a Quadlet file, which podman makes a systemd service, rather than a script
of ours, since systemd already does the restarts, the start at boot and the log, and the same file
serves a desktop and a home server. It names llama.cpp's own image, as apt keeps 8681 for 26.04's
life and newer models want a newer one (LFM3 wanted b11960, `R_model_eval`), by a tag that moves
rather than a digest: nobody here bumps it, and `podman pull` is the user's to run. apt's is too old
for Qwen4 (`R_qwen4_memory`), so NVIDIA's graphics need NVIDIA's toolkit (`R_podman_gpu`). It has a key even on
loopback, since llama-server otherwise lets any web page use the model (`R_llama_server_embedded`).
The doctor asks the server for its models and tries the key, and installs nothing for it.

Both start at login, so an agent's boot waits while `/health` says the model is loading or
downloading (`R_llama_loading`), rather than fail the first question of the day. Only then: a server
that refuses the connection may be stopped for good, and the user is better told at once. Only at
the boot, too: in a conversation already open, a question to a server just restarted fails, and is
asked again. A llama.cpp router starts with no model loaded, so there the boot has it load the one
the conversation runs on (`R_llama_router_loading`): the first question's own request would do the
same, but show "Thinking…" for the whole of a download.

## D_one_model — Why one model on the user's own machine, rather than Siri's small model on the device and bigger ones in a cloud?

Siri runs a 3B model on the Mac and hands harder requests to bigger ones in Apple's Private Cloud
Compute (`competitors.md`). Puri runs no cloud tier (owner, 2026-11-25): *local first*, and a user
who wants a bigger model runs or rents one and gives its `url`, the conversation then leaving, as
the config says. Nor would a small model in front of a big one buy speed on one machine: a 35B-A3B
reads only some 3B of its weights a token, so a 4B writes no faster, and on the 890M, both
thinking, Qwen 3.5 4B took 33 s a turn to Ornith 1.5's 24 s and was right less often
(`R_model_eval`). A router would add a model call before each answer. So Puri runs one model, the
same everywhere (`D_starter_model`), and never on the NPU (`D_no_npu`).

## D_no_npu — Why the GPU and not the NPU, though the NPU draws half the power?

Speed no longer rules it out: FastFlowLM, through Lemonade, runs Qwen 3.5 4B on the HX 370's NPU,
reading a prompt as fast as the 890M and writing 1.3–1.5× slower, at 18.5 W above idle against
35 W (`R_qwen_npu`). Four other things do (owner, 2026-11-25). It runs small models only, which
Puri doesn't support (`D_starter_model`), and an XDNA NPU always sits beside an iGPU, which runs the
same Qwen faster, or a 35B-A3B where memory allows. The same weights did worse there: 74 % of the eval's first 14 tasks
against 90 % on llama.cpp, looping on tool calls. The saving, 0.45 J a token, comes to a tenth of
a watt-hour per thousand, and only while it answers: a loaded model idles on either chip. And
Lemonade comes as a snap and FastFlowLM runs on AMD alone, neither from apt. FastFlowLM 1.0.11
kept a `think: false` across requests, so 1.0.13 might lift the 74 %, but not the first reason.

## D_starter_model — Why Qwen4 35B A3B for everyone, rather than a 4B model that runs on more computers?

Until 2027-01-02 the guide started everyone on Qwen 3.5 4B, a short download and the likeliest to run.
But small models know too little: it failed at translating the owner's Finnish mail, did 76 % of the eval's tasks to
the 35B-A3B Ornith 1.5's 92, and passed a payment redirect's new account on as real in most runs
(`R_model_eval`). A new user judges Puri by those answers, so Puri now supports one class of model,
and names the computer it takes before anything is installed (owner, 2027-01-02). The price: many
computers can't run it. A small model still works, as any that calls tools reliably at 64K does,
but the site gives it no guide, tuning or measurements.

Qwen4 over Ornith, its equal in size, is the owner's expectation that it's slightly better, not a
measurement: the eval hasn't run it. So the site claims no score or speed for it, and tells every
user to check payment details themselves, as Ornith's clean record there isn't Qwen4's.

Two ways to run it. Integrated graphics, on llama.cpp: 40 GB of memory, 32 as the bare minimum
(`R_qwen4_memory`), which the n-gram table left on the SSD makes possible; the file is `UD-IQ4_XS`
for both, as the bigger `UD-Q4_K_XL` fits 32 GB only on a headless computer that runs nothing else (owner,
2027-01-02), and `--cache-ram 2048` keeps llama.cpp's prompt cache from taking 8 GiB of what's left. A
graphics card of 12 GB or more, on Strata, which changes daily: the site links its container guide, names
only what Puri needs of it, and has the user test it. A card of 32 GB holds the model on llama.cpp too. An 8 GB
card isn't enough (`R_qwen4_memory`). Thinking is on, since with it off the eval's models were right
less often, Ornith too; only the titler runs it off (`D_titler_model`).

## D_shortcut_portal — Why does a Flatpak bind its shortcut through the portal and start at login, rather than have the user bind a command in GNOME's Settings?

The sandbox can't write GNOME's settings, as `Setup::Install` does for a checkout. By hand it's a page of
Settings and a command to type, where the portal takes one button and one dialog of GNOME's (owner, 2027-01-02). The
price is a resident process, some 116 MB: the portal's key reaches only a running Puri, so it starts at login,
hidden, and in return each press is instant. Where the portal is missing, before GNOME 48, the
check gives the command to bind by hand.

It is one of the checks, so the first screen offers it beside what else Puri needs, and nothing asks
unbidden: the portal can't say beforehand whether it would show its dialog (`R_portal_shortcut`), so Puri remembers that
the user agreed, and binds by itself only then. The start at login it asks for once, with the key, as asking again
would undo the user's own switch in GNOME's Settings. It is Setup's, on ruby-dbus, as Ruby-GNOME can't
read the portal's answers. A press comes back as a D-Bus activation, as from `gapplication launch`, so
one path opens the window in a checkout and in a Flatpak. A Puri whose config is broken stays, too, until the first
press, or the key would do nothing and say nothing.

## D_release_check — Why does a Flatpak ask GitHub for its newest release, and only say that it is out, rather than update itself?

Nothing else tells the user, as a Flatpak installed from a file never updates (owner, 2027-01-02). A repository that
updates it needs a signing key to guard and a second place to publish to, for an app with no users yet. So Puri looks
and says so in the popup, and the user downloads the file, quits Puri and installs it; a button that did all that would
hand a thief with the owner's GitHub account every computer that has Puri.

On by default, though it's the one connection Puri makes unasked to a service the user didn't choose: who never hears
of a release goes without its fixes. GitHub gets an IP address and Puri's name, no version, and the settings switch it
off. At each start, and once a day, as Puri starts at login and a laptop that is only suspended may not start it again for
weeks. Of the answer only a version number is taken, and the page that opens is a fixed address. It reads where
`releases/latest` redirects, not GitHub's API, which allows 60 requests an hour from an address a whole office may
share. A checkout never asks: git updates it.

## D_setup — Why one `bin/setup` that installs and is the doctor, rather than the guide's dozen commands or a package?

So a user who isn't a programmer gets Puri running with little to understand (owner,
2026-11-25): the apt line, `git clone`, `bin/setup`, the model server, the shortcut. Run again, it checks each piece
the long guide sets up and fixes what needs no sudo once the user says yes; sudo it only prints,
and it sits in the clone, read before it runs, never `curl | sh`. Ruby's stdlib until `bundle
install`, one of its fixes, then a process of its own under the bundle, which pins newer json and
net-http than the ones already loaded. The config is written only when
missing, `docs/config.json` as it is, and decides the rest: the doctor asks its `servers` for the
models it names, and leaves running one to the user (`D_model_server`). The stdlib stage, which
runs before Core and its gems can load the config, checks Puri's own packages alone; the guide's apt line
carries podman too, so its path meets one sudo. Its checks from the model on are `Setup::Checks`, the windows' own (`D_settings_window`).
`bin/setup` is Rails' name for this job; `rake setup` can't run before the gems. No
package, apt's or Flatpak's, until Puri is popular enough to warrant one (owner, 2026-11-25):
git is enough. A Flatpak's sandbox would need holes for the Thunderbird profile, localsearch,
podman and Rhythmbox's D-Bus; a Launchpad PPA, building from source with the gems vendored, is
the likelier road.
