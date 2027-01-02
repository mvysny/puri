# A Flatpak repository of our own, so that Puri updates by itself

**Waits for the owner** (on hold, 2027-01-02): releases installed by hand are simpler, as Horda's are, and come first:
`design/ideas/flatpak.md`. Worth another look when installing them by hand proves too much.

Goal: `flatpak update` and GNOME Software bring a new Puri, and the user does nothing.

## The shape

The first install comes from the GitHub release, the updates from GitHub Pages, and nothing built goes into git:

1. `flatpak build-bundle --repo-url=… --gpg-keys=…` makes `puri.flatpak`. Installing that file also adds the repo as a
   remote, with the key.
2. The release script, on the owner's computer, builds and signs the repo, with the version before in it for the delta,
   and uploads `puri.flatpak` and `repo.tar` to the release.
3. A Pages workflow unpacks the newest `repo.tar` beside `docs/` and deploys both, so the repo is at
   `puri-ai.de/flatpak/`. Pages publishes `/docs` from `master` now, and would have to switch to GitHub Actions, as
   Horda's does.

## Tried (2027-01-02, Flatpak 1.18.6)

With Puri's own build, a scratch installation (`FLATPAK_USER_DIR`), a throwaway key and a local web server:

- **A bundle made so adds the remote,** with `gpg-verify` and `gpg-verify-summary` on, and `flatpak update` then took
  the next version from the repo.
- **The repo can be rebuilt from the bundles alone,** `flatpak build-import-bundle` for each, then
  `flatpak build-update-repo --generate-static-deltas`. The delta between two such versions isn't made by itself, as they
  have no common history: `ostree static-delta generate --from=… --to=…`.
- **An update of one changed line took 7.5 KB,** in 8 files.
- **One version is 71 MB in 9,800 files,** the delta for a first install included 85 MB. Versions share the files that
  didn't change; pandoc alone is 39 MB.
- **With the signed summary replaced by an unsigned one** the client didn't update, and kept the version it had.
- Not tried: the Pages workflow, `repo.tar`, GNOME Software, and whether a newer bundle with `--repo-url` gives the
  remote to whoever installed a bare one before.

## What to know

- **Releases can't serve the repo itself.** OSTree can fetch content from another address than the metadata
  (`contenturl`, `man ostree.repo-config`), but asks there for `objects/ab/cdef….filez`, and a release's files have
  flat names. Flatpak's man pages have no option that sets it, either.
- **Pages' limits:** a site of 1 GB, a soft 100 GB of traffic a month, 10 minutes for a deployment
  (<https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits>). So keep only the last few
  versions.
- **The address is baked into each installation,** so it has to be on the owner's domain.

## What it costs

- **A GPG key to guard and back up.** Kept off GitHub, it stops a thief with the GitHub account from sending an update to
  those who have Puri. Lost, every user has to reinstall.
- **Updates arrive unread.** Horda decided against a repo for that and for the key (its `D_flatpak_file`,
  `D_release_trust`).
