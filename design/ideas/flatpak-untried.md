# What nobody has tried of the Flatpak yet

0.1 was followed through the install guide in VMs (2027-01-02), Ubuntu 26.04 from top to bottom and Fedora 45 up to a working
answer, with a made-up mailbox and a 0.8B model. On the owner's Fedora everything worked with a real model (2027-01-01). Left:

- **The guide's own model on real graphics,** on a computer that follows the guide from the start.
- **The link to a newer release,** which needs a 0.2, and the browser through the portal.
- **Music on Ubuntu,** whose Rhythmbox is 3.4.9, and with a library of thousands; Flathub's Rhythmbox.
- **A real attachment through the model,** and office files on Fedora.
- **A GNOME older than 48,** whose users bind the key by hand.
- **aarch64:** `flatpak/sources.rb` picks x86-64's prebuilt nokogiri and sqlite3, and the release has one file.

Worth doing, none of it urgent:

- **The specs on the bundle's own libraries,** as Horda runs its (`tests/in-flatpak`). Core's on Ruby 4.0 are the cheap part.
- **The release check at a login before the Wi-Fi is up** asks again only after an hour.
- **Two findings to report:** pandoc's empty XLSX cells (`R_flatpak_pandoc`), to pandoc; and that pikuri-extractors refuses a DOCX,
  XLSX or PPTX whose first 4 KB hold other parts, such as a thumbnail, as it sniffs only those. Both seen with files made by hand.
