#!/bin/sh
# Turns an office file into Markdown for the Flatpak's Puri, as `Pikuri::Extractors::Documents`
# asks of a `converter:`: the format as the only argument, the file on stdin, Markdown on stdout.
#
#   /app/libexec/puri-convert docx < offer.docx
#
# The file is a stranger's, so pandoc reads it in a sandbox inside Puri's: no network, no files but
# the runtime's and /app's, a /tmp of its own (design/decisions.md, `D_extractors`). The time limit
# is inside too, below the 300 s after which pikuri-extractors gives up, as killing flatpak-spawn
# leaves what it started running.
set -eu

if [ "${1:-}" != --inside ]; then
  exec flatpak-spawn --sandbox --no-network --watch-bus \
    timeout --kill-after=5 240 "$0" --inside "${1:-auto}"
fi

format=$2
file=$(mktemp)
cat > "$file"

# `auto` is a file whose first 4 KB don't tell, such as each one LibreOffice writes for Microsoft's
# formats. The names of a zip's entries stand in it uncompressed.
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
# --sandbox keeps pandoc from following the file's own links; past 1 GB of memory it gives up.
exec /app/libexec/pandoc +RTS -M1g -RTS --sandbox -f "$format" -t gfm --wrap=none "$file"
