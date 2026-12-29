# Puri Web: a second client, for the phone and the iPad

Goal: the same Core, served as a web page to an iPhone or an iPad, from an always-on box at home.

**On the branch `puri-web`, to be rethought** (owner, 2026-12-29): cut from master so that it holds
nothing back there. The branch has the working `exe/puri-web`, its gems, its `[web]` table, its specs,
`D_puri_web`, `R_tailscale_serve_path`, `R_musickit_js` and the long version of this file.

Master keeps what a head away from the box needs of Core: `Protocol::Handoff`, `Protocol::Markup`,
`Backend#event_file`, `Core::Head::REMOTE` and `Core::Handoff`, which the specs drive.
