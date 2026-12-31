#!/bin/sh
# Turns an office file into Markdown for the Flatpak's Puri, as `Pikuri::Extractors::Documents`
# asks of a `converter:`: the format as the only argument, the file on stdin, Markdown on stdout.
#
#   /app/libexec/puri-convert docx < offer.docx
#
# The file is a stranger's, so pandoc reads it in a sandbox inside Puri's (design/decisions.md,
# `D_extractors`): no network, no session bus, a /tmp of its own, and of the host's files only the
# runtime's, /app's and what Flatpak shows every app, such as the fonts.
set -eu

# --watch-bus ends pandoc too when Puri crashes, if it is still in the sandbox's process group. When
# Puri quits, flatpak-spawn gets a TERM, and pandoc runs on to its end or its time limit. env,
# because the sandbox starts with the variables of the user's session. --directory is for a call by
# hand, from a folder that the sandbox lacks: the gem calls from / anyway.
if [ "$1" != --inside ]; then
  exec flatpak-spawn --sandbox --no-network --watch-bus --directory=/ \
    env -i PATH=/usr/bin "$0" --inside "$1"
fi

# --sandbox keeps pandoc from following the file's own links. Past 1 GB of heap it gives up with 251;
# timeout says 124, or 137 when it had to kill. --foreground keeps pandoc in the process group.
exec 3>&1
status=0
said=$(timeout --foreground --kill-after=5 240 /app/libexec/pandoc +RTS -M1g -RTS --sandbox \
  -f "$2" -t gfm --wrap=none 2>&1 >&3) || status=$?
case "$status" in
  124 | 137 | 251) echo "This file is too big for Puri to read: converting it takes over 1 GB of memory or 4 minutes" >&2 ;;
  *) printf '%s\n' "$said" >&2 ;;
esac
exit "$status"
