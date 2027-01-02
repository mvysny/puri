# Quick install: the site leads with `bin/setup`

Goal: a privacy-minded user who isn't a programmer gets Puri running in a few commands, with
nothing to configure and no moving parts to understand (owner, 2026-11-25). Two paths: the quick
one, for whoever just wants it running, and today's `install.html`, the long one, for the power
user who wants every setting.

Built (2026-11-25): `bin/setup`, the setup that is also the doctor (`D_setup`, `Puri::Setup`). The site leads with it: the front page's "Install (Super-Quick)", and
the guide's "Super-quick" above "Step by step". The "why there's no one-line installer" box is gone
(owner, 2026-11-25). The model server went back to the user (2026-12-29, `D_model_server`), so the
quick path has a second page now, `server.html`, and dictation waits until Puri runs (`D_dictation_later`).
Could it be shorter?

- **The key by hand:** the user copies it from `~/.config/llama-server/env` into the config. The
  doctor could offer to, where the config's server is this computer and has no key.

## `models.html`

- **The funnel** (owner, 2026-11-25): a user who got hooked on Puri is the one who later sets up
  a desktop PC or a home server for it. Since 2027-01-02 nobody is led in through a small model
  (`D_starter_model`), so what lets a user without the hardware try Puri is open: a video, or a hosted
  model's key. `models.html` has the home server over Tailscale, the laptop's battery spared. It can also say what
  Siri can't: no account, no subscription, no server of ours.

## Untested

- **`localsearch reset --file ~/Documents`** brings the office files' text back once
  `localsearch-extractor-office` is in, as the setup assumes; the guide's step 6 resets the whole
  index instead (`R_localsearch_cli`). Check on the VM: install the extractor, run `bin/setup`,
  say yes, wait, run it again.
- **Both paths, top to bottom,** on a clean 26.04 VM. The quick one's headless half, the apt
  line to the doctor's second run, is `rake end_to_end_test`; left for the VM are the shortcut
  opening Puri in a real session, a GPU, and the long guide, whose calendar click path
  (right-click the calendar → Properties → Offline Support) was written from memory; check it in
  Thunderbird.
