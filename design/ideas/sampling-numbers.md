# The sampling numbers: where a model's temperature and top_p come from

v2 (owner, 2026-12-29). The settings window shows no sampling numbers (`D_settings_window`): it keeps the
`params` a config has, and drops them when the model changes. So whoever picks another model there runs
it on the server's own defaults, not its model card's numbers, unless they edit the file by hand, as
`docs/models.html` has them do for Ornith.

They may go in `server.html`'s `Exec=` line, beside the model they belong to: whoever changes the model
changes them there. Then `params` could leave `docs/config.json`, and the config too.
