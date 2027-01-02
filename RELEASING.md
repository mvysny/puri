# Releasing Puri

A release is a tag in git and `puri.flatpak` on GitHub's page for it. Every two weeks, look whether
one is due; sooner if a hole in something that the Flatpak brings is being used and a fix is out.

You need `flatpak`, `flatpak-builder`, `elfutils`, `mutter` and `gh`, logged in, on a Linux with some
10 GB free, and the GNOME SDK, which `rake flatpak` says how to get.

## Is one due?

1. See what master has that the last release hasn't: the top of `CHANGELOG.md`. If that is nothing,
   and nothing below is newer either, you are done.
2. Raise the gems, and GTK's binding, which the lockfile doesn't have. The last line says what changed;
   nothing means that all were the newest:

   ```
   bundle update && bundle lock --add-checksums
   bundle exec rake flatpak:ruby_gnome
   git diff --stat
   ```

3. Compare the newest releases of the programs that the Flatpak brings with what it has:

   ```
   for r in BurntSushi/ripgrep jgm/pandoc yaml/libyaml protobuf-c/protobuf-c; do
     echo "$r $(gh release view --repo $r --json tagName --jq .tagName)"; done
   gh release list --repo ruby/ruby --limit 30 | grep 'v4\.0\.'
   curl -s https://download.gnome.org/sources/libshumate/1.7/ | grep -o 'libshumate-[0-9.]*[0-9]\.tar\.xz' | sort -uV
   grep -E ' url: |^runtime-version' flatpak/io.github.mvysny.Puri.yml
   ```

   For a newer one, put its address and its hash into the manifest: GitHub's page of a release shows the
   hash of each file, Ruby's and libshumate's come with their announcements. ripgrep and pandoc have two, one for
   each processor. pandoc's two licence files, further down, are of the same version: `curl -fsSL <address> | sha256sum`
   gives their hashes.
4. Run `bundle exec rake`, then commit and push.

New versions of the GNOME runtime need no change here: Flathub sends them to the users. A newer *major*
one does: raise `runtime-version`, before Flathub ends the old one's support.

## Make it

`lib/puri/version.rb` holds the version: between releases the one to come, with `.dev`, as Ruby writes
what Gradle calls `-SNAPSHOT`. Here, `0.1` is released and `0.2` is next.

A version is `major.minor`, or `major.minor.bugfix`, numbers alone: `0.3`, never `v0.3` or `0.3.0`. The
tag is the same, as Puri reads it to tell whether a newer one is out (`D_release_check`), and Ruby's
`Gem::Version` says which comes first.

- **minor** goes up with a release that brings something new: `0.3`, and after `0.9` comes `0.10`.
- **bugfix** goes up with one that only fixes: `0.3.1`. Put it in place of the `0.4.dev` that master has by
  then; after the release, master is on the way to `0.4.dev` again. A build of one's own that says
  `0.4.dev` isn't told of `0.3.1`.
- **major** goes up when the owner says so.

1. Check that the checkout is clean, and is what GitHub has. This has to end with one line, with no
   `ahead` or `behind` in it, and no files under it:

   ```
   git switch master && git pull && git status -sb
   ```

2. Check that CI is green for that commit. No line means that it hasn't started:

   ```
   gh run list --commit $(git rev-parse HEAD)
   ```

3. In `CHANGELOG.md`, look through the part of this release: `git log` since the last tag shows
   whether something is missing. Put today in place of `not released yet`. In `lib/puri/version.rb`, change
   `0.1.dev` to `0.1`. In `data/io.github.mvysny.Puri.metainfo.xml`, add the release on top of `<releases>`,
   which comes after the last `<url>`:

   ```xml
   <releases>
     <release version="0.1" date="2027-01-31"/>
   </releases>
   ```

   Check that the three agree, and commit them. Don't push yet:

   ```
   bundle exec rspec spec/data_spec.rb
   git commit -am "Puri 0.1"
   ```

4. Build it. Its last lines have to say `0.1`, and a commit without `-dirty`, which step 6 needs:

   ```
   bundle exec rake flatpak
   ```

5. Install it, test it, and then try it yourself: the shortcut, a question, one about your mail, and the
   settings. CI did the test on Ubuntu, so do this on Fedora, with its kernel and SELinux. Quit your own Puri
   first: while it runs, the shortcut only shows its window, and you would try the old one.

   ```
   gapplication action io.github.mvysny.Puri quit
   flatpak install --user build/puri.flatpak
   bundle exec rake flatpak:smoke
   flatpak run io.github.mvysny.Puri
   ```

   If something is wrong, fix it, commit and push, so that CI tests the fix. Then go on from step 2,
   without step 3, which is done.

6. Tag the commit that `rake flatpak` named, here `1a2b3c4`, as master may have moved on since. Publish it
   with the file, and with that commit's part of `CHANGELOG.md` as the notes; read them before the
   last line. `--atomic` pushes no tag if GitHub refuses master:

   ```
   git tag -a 0.1 -m "Puri 0.1" 1a2b3c4
   git push --atomic origin master 0.1
   git show 0.1:CHANGELOG.md | awk '/^## /{on = $2 == "0.1"; next} on' >build/notes.md
   sed -nE 's|.*/jgm/pandoc/releases/download/([0-9.]+)/.*-amd64.*|\n`puri.flatpak` contains pandoc \1, under the GPL. Its source: https://github.com/jgm/pandoc/tree/\1|p' \
     flatpak/io.github.mvysny.Puri.yml >>build/notes.md
   cat build/notes.md
   gh release create 0.1 build/puri.flatpak --verify-tag --title "Puri 0.1" --notes-file build/notes.md
   ```

   The `sed` says where pandoc's source is, which the GPL wants beside the download. Not `--generate-notes`: GitHub lists only the pull requests, and most of Puri goes straight to
   master.

   From then on every Puri tells its user of it within a day, and GitHub lets nobody change the file or the
   tag, you included, as the repository has immutable releases on. Something wrong with it is fixed by the
   next version. Check that the setting is still on, and that GitHub vouches for the file:

   ```
   gh api repos/mvysny/puri/immutable-releases
   gh release verify-asset 0.1 build/puri.flatpak
   ```

7. In `lib/puri/version.rb`, change `0.1` to `0.2.dev`. In `CHANGELOG.md`, start `## 0.2 (not released yet)`
   above the last release. Commit and push:

   ```
   git commit -am "On the way to 0.2"
   git push
   ```
