# Reading Flathub's Thunderbird from Puri's Flatpak

Whoever runs Thunderbird from Flathub gets no mail and no calendar in Puri, and the first screen says so. Postponed (owner,
2026-12-29).

Its profile is in `~/.var/app/org.mozilla.thunderbird/.thunderbird` (`R_flatpak_thunderbird`). thunderbird_desktop finds it there
since `2539c96`, so a checkout of Puri reads it. What is left is a `:ro` mount in the manifest for it, and for the ESR's
`org.mozilla.thunderbird_esr`, the guide's "What Puri may reach", and trying it.
