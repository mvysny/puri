# The doctor as Puri's first screen, and a settings window

Goal (owner, 2026-12-29): with the Flatpak (`flatpak.md`) in `bin/setup`'s place on the desktop, its
doctor runs in Puri's first screen, and perhaps the config gets a window. Then all of Puri's code
is in the sandbox, and the user needs no terminal for Puri itself; the model server is still theirs
to run (`D_model_server`).

**It may be a window of its own** (owner, 2026-12-29): the promise of one main window is gone from
`AGENTS.md`, as it got in the way of a good design here.

**The window owns `config.toml`** (owner, 2026-12-29): it writes the file, and the comments go, as
their text is in the window. It stays a plain file that can be edited by hand. Puri needs a TOML
writer for it: tomlrb only reads.

## What is left of the doctor

A bundle brings its own packages, gems, `whisper-cli` and converters, and its desktop entry, so
`Setup::Packages`, `Bundle`, `Converter`, `Whisper` and most of `Install` have nothing to check. What
is left, all of it the user's own things:

| Check | In the sandbox |
|---|---|
| The model server answers, takes the key, has the model | the same, over the network |
| Dictation's model | the same download, into the app's own folder, with a progress bar and Cancel |
| Thunderbird: a profile, its global search, each calendar's Offline Support | the same, read from the `:ro` profile; new: Thunderbird is the default for `.eml` and `.ics` |
| Documents in GNOME's file index | asked through the portal. Reading or adding a Search Location, and `localsearch reset`, are out of reach, so the user gets told where in GNOME's Settings |
| The shortcut | postponed, with whether Puri starts at login (`Q_flatpak_shortcut`) |

## Shape

- **The checks are data, not terminal lines.** Today `Doctor` words them for a `Terminal`. Core would
  hand Desktop a list through Protocol, each a state (fine, a note, needs you), a sentence and
  perhaps one action, "Download, 488 MB", so Desktop only draws, as everywhere, and never names Setup.
- **One list, two places:** the first screen while something needs the user, and the settings window
  later, beside the setting that each check is about: the server's row says whether it answers.
- **Asked again on its own** when the user comes back to the window, rather than "run bin/setup again".
- **Puri must start without a working config or model,** to have a first screen at all. Today a
  missing config or a mistake in it stops the start, in a dialog.
- **The window's rows are the config's tables:** the server's address and key and its model, picked from
  those the server lists; mail; documents and their folder; maps; weather; dictation and its
  language; web search's keys. Each says what it sends out of the computer, as `docs/config.toml` does
  now. libadwaita has the rows.

## Open questions

- `Q_settings_params`: a model's `[llm.params]` are its card's numbers, which no user should type. Does
  Puri carry them for the models `docs/models.html` names, and send none for any other?
- `Q_settings_apply`: does a change take effect at once, or at Puri's next start? Core reads the config
  once.
