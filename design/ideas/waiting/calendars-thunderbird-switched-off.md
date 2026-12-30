# The setup check misses a calendar that Thunderbird switched off

**Waits for [thunderbird_desktop#17](https://github.com/mvysny/thunderbird_desktop/issues/17)**, a public
`Calendar#unsearched`: each calendar no search sees, with the reason, `:not_stored` or `:switched_off`.

Thunderbird switches a calendar off by itself, after a failed login for example. The model's calendar
search says so since pikuri `f715ad6f`, but the check behind `bin/setup` and the settings window doesn't:

- With Offline Support on, or when the calendar's add-on is missing, it says nothing of that calendar.
- Otherwise it only advises Offline Support, which doesn't switch the calendar on again.

`Setup::Calendars` parses `calendar.registry.*` in `prefs.js` itself, a second copy of the gem's rules.
By them it has two smaller faults, both read from the code, not tried: it names what is left of a removed
calendar, and an add-on's calendar that is on disk though its prefs don't say so.

## What to do

- `Checks#mail` asks the gem's `reader.calendar.unsearched`, and words each reason:
  - `:not_stored`: today's advice, Offline Support.
  - `:switched_off`: "Thunderbird switched the calendar “Work” off by itself, after a failed login for
    example: in Thunderbird, right-click it, then Properties, and switch it on."
- It then reads the calendar databases too, so `Busy` and an unreadable one need a line of their own, as
  `mail_index` has for the mail. Today's check reads `prefs.js` alone and can't fail so.
- `lib/puri/setup/calendars.rb` and its spec go; the cases move to `checks_spec.rb`, on `FakeProfile`.
- `docs/install.html`'s "The calendar is empty" names only Offline Support; add the switched-off calendar.
