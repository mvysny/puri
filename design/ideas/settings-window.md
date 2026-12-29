# The doctor as Puri's first screen, and a settings window

Goal (owner, 2026-12-29): with the Flatpak (`flatpak.md`) in `bin/setup`'s place on the desktop, its
doctor runs in Puri's first screen, and perhaps the config gets a window. Then all of Puri's code
is in the sandbox, and the user needs no terminal for Puri itself; the model server is still theirs
to run (`D_model_server`).

**It may be a window of its own** (owner, 2026-12-29): the promise of one main window is gone from
`AGENTS.md`, as it got in the way of a good design here.

**The window owns the config, which becomes JSON** (owner, 2026-12-29): `config.json`, in the same
folder. The window writes it, and the comments go, as their text is in the window. It stays a plain
file that can be edited by hand. Ruby's own `json` reads and writes it, so tomlrb goes and Puri needs
no TOML writer; typemap words its errors for JSON too. An old `config.toml` is not read or converted.
The switch comes with the window, not before: until then the user edits the file by hand, and the
comments are its manual. `bin/setup`, `rake eval`, the specs and the pages in `docs/` that show TOML
change with it.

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
- **The window's rows are the config's tables:** the servers and the models, a list each; mail; documents and
  their folder; maps; weather; dictation and its language; web search's keys. Each says what it sends
  out of the computer, as `docs/config.toml` does now. libadwaita has the rows.

## Servers, models and Apply (owner, 2026-12-29)

- **Servers are a list,** with add, edit and delete. Add and edit are one dialog, with a Test button:
  the server answers, takes the key, and lists its models. A failed test doesn't stop the user from
  saving, as the server may just be off. `Setup::ModelServer` does this check today.
- **A server's `id` is made up by Puri and never changes,** and the list shows the address, so an edit
  can't break a model's reference to its server; only a delete can.
- **Models are a list too,** each with its server, its model, picked from those the server lists, and
  "Thinking". The first is the default, and it writes the titles.
- **"Thinking" is a checkbox, on by default.** It sends `enable_thinking` as `true` or `false`, never
  nothing, as the model's own default differs per model. Titles always go without thinking.
- **The sampling numbers wait for v2.** The window shows none; it keeps the `params` a file has, and
  drops them when the model changes. v2 may put them in `server.html`'s `Exec=` line, beside the model.
- **"Apply and restart" is one button.** It runs the new settings through `Config`'s own checks before it
  writes the file, and shows what's wrong in an error dialog, the file untouched. No server is asked.
  `Config.load` has these checks, a model naming no server included, but only reads files and stops at
  the first mistake, and its messages name the file's keys, which the window's user never sees.
- **The restart:** `exe/puri` leaves its main loop, closes Core and `exec`s itself, without
  `--gapplication-service`, so that the window comes back; untried in the Flatpak. Closing cuts off a
  running answer, so the button says so while there is one. Puri Web isn't restarted.

## The JSON follows the window (owner, 2026-12-29)

```json
{
  "servers": [{ "id": "s1", "url": "http://127.0.0.1:8080", "api_key": "…" }],
  "models":  [{ "server": "s1", "model": "ggml-org/Qwen3.5-4B-GGUF:Q4_K_M", "thinking": true }]
}
```

- **No titler entry:** Core makes the titles' connection from the first model, with thinking off.
- **One file, no layers under `/etc/xdg`:** the window couldn't say which layer a value came from.
- **No care for old files:** Puri has no users but the owner yet, so the format may break freely.
