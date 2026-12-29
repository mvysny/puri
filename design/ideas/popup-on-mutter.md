# The popup on Mutter: resizing, a second hotkey

Placement is settled (`R_mutter_placement`): the window has its expanded size from the start, the
pill at its top. Still open:

- **The history sidebar widens the window to the right**, off center, as Mutter keeps the top-left
  corner of a window that resizes itself: x=643 stays, 634 px become 914 on a 1920 px screen.

## Open questions

- `Q_user_resize`: does the next popup remember a size the user dragged, or always open at
  33 % × 70 %? Can the expanded window be resized from its edges on Mutter? The pill can't: its
  input region leaves the edges out.
- `Q_copilot_key`: besides Super+Alt+Space, also bind the Copilot key (Shift+Super+F23) where a
  keyboard has one, the one key that already means "assistant"?
- The XDG `GlobalShortcuts` portal instead of a custom keybinding: which GNOME version
  implements it, and is it worth it now that the keybinding works?
