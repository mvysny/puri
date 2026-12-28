# Flatpak: one file from the GitHub release, sandboxed, for every distro

**Paused (owner, 2026-12-28)**, a brainstorm: nothing below was built or run in a sandbox. Claims
marked *(docs)* come from a man page or a project's documentation, the rest is reasoning.

Goal (owner, 2026-12-28): a `.flatpak` on the GitHub release page that the user downloads and
installs by hand, on any Linux distro. The sandbox is an extra layer: it keeps buggy code from
doing random damage. It isn't what keeps the trifecta apart; the tools do that. Until then
`D_setup` stands: `bin/setup`, and no package.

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
| llama-server, whisper-cli | No podman, so no llama.cpp image (`D_llama_image`). Bundle Vulkan builds instead, `--device=dri`; `LlamaServer::Runtime` already falls back to a llama-server on `PATH`. The bundle then pins llama.cpp, as the image's digest does. CUDA and ROCm would be extra work, and Vulkan on NVIDIA's driver is untried |
| Office files and PDFs (`D_extractors`) | No podman. `flatpak-spawn --sandbox --no-network` *(docs)* runs bundled parsers with no network and no files: the same isolation, for every user |
| Document search | TinySPARQL's portal, `--add-policy=Tracker3.dbus:org.freedesktop.LocalSearch3=…` *(docs)*. It grants by graph, not by folder, so Puri could read the text of everything indexed, and `Roots` stays the only gate. Needs localsearch on the host |
| Documents folder | `xdg-documents:ro`, `xdg-documents/Notes:create`; another `folder` in the config needs a `flatpak override` |
| Reading Thunderbird | each profile root `:ro`: `~/.thunderbird`, the snap's, the Flatpak's |
| Drafts, replies, `.ics` | pikuri runs `thunderbird <file>`, which isn't there. The OpenURI portal opens the default app, perhaps not Thunderbird |
| Rhythmbox | talk to its bus names |
| Mic | the PipeWire or PulseAudio socket, and `pw-record` in the bundle |
| Shortcut, autostart | the GlobalShortcuts (GNOME 48 and later) and Background portals, in place of `Setup::Install`'s gsettings and files |
| GNOME Maps | `Gio::AppInfo.all` won't list the host's; Maps takes `geo:` and `maps:` URIs, perhaps through the portal |

Never `flatpak-spawn --host`: it runs anything on the host, and the sandbox is then for show.

## The work beside the holes

- **Ruby, ruby-gnome, libshumate and every native gem** built from source in the manifest. Today
  the distro does it.
- **A graphical first run.** `bin/setup` is a terminal program that checks apt's packages; a bundle's
  user needs the model download and the config inside Puri. Any other package would need it too.
- **Any distro, not any desktop.** Search needs localsearch, or recoll some other way, and the
  shortcut a desktop with the portal. What should Puri do on KDE?

## Open questions

- `Q_flatpak_compose`: does a draft reach Thunderbird through OpenURI, `.eml` and `.ics` included,
  when Thunderbird is a snap or a Flatpak itself? The likeliest to sink the idea, so try it first.
- `Q_flatpak_search`: does pikuri's query, `fts:match` and snippets, run through the portal, and is
  the `tinysparql` command in the GNOME runtime?
- `Q_flatpak_shortcut`: does the portal's shortcut start a Puri that isn't running, or must it
  autostart?
- `Q_flatpak_updates`: a bundle alone, or a repo beside it?

## Worth doing without it

pikuri looks for Thunderbird's profile in the snap's and apt's folders only; its `Profile` calls
Flatpak out of scope. Whoever runs Thunderbird from Flathub gets no mail or calendar in Puri.
