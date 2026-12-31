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
# because the sandbox starts with the variables of the user's session.
if [ "${1:-}" != --inside ]; then
  exec flatpak-spawn --sandbox --no-network --watch-bus --directory=/ \
    env -i PATH=/usr/bin "$0" --inside "${1:-auto}"
fi

format=$2
file=$(mktemp)
cat > "$file"

# `auto` is a file whose first 4 KB don't tell. The names of a zip's entries stand in it uncompressed.
has() { LC_ALL=C grep -qaF "$1" "$file"; }
if [ "$format" = auto ]; then
  if has word/document; then format=docx
  elif has xl/workbook; then format=xlsx
  elif has ppt/presentation; then format=pptx
  fi
fi

case "$format" in
  docx | xlsx | pptx | odt | epub | rtf) ;;
  *)
    echo "Puri reads DOCX, XLSX, PPTX, ODT, EPUB and RTF here, and this file is none of them; an older .doc, .xls or .ppt has to be saved as one first" >&2
    exit 64
    ;;
esac
# --sandbox keeps pandoc from following the file's own links. Past 1 GB of heap it gives up with 251;
# timeout says 124, or 137 when it had to kill. --foreground keeps pandoc in the process group.
status=0
timeout --foreground --kill-after=5 240 /app/libexec/pandoc +RTS -M1g -RTS --sandbox \
  -f "$format" -t gfm --wrap=none "$file" 2> "$file.err" || status=$?
case "$status" in
  124 | 137 | 251) echo "This file is too big for Puri to read: converting it takes over 1 GB of memory or 4 minutes" >&2 ;;
  *) cat "$file.err" >&2 ;;
esac
exit "$status"
