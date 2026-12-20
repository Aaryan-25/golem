# Golem 4 (built from scratch)

The new OS, built from pieces, with no Guix or Nix underneath. `make.sh` is the glue: every piece is built into
its own folder on the system, `/pieces/NAME-VERSION/`, with a note (`piece`) saying what it does, where it came
from, its fingerprint, what it was built with and which pieces it needs. Every other file is a link into a piece
(`/bin/curl -> /pieces/curl-8.17.0/bin/curl`), so Mask's map (`mask where`, `mask map`, `mask breaks`) covers all
of it. The build stops if any file belongs to no piece, or if a piece needs one that isn't there.
The borrowed compiler that built everything is on the map too, as the piece `seed`.

Each piece is a folder in `pieces/`, with an `about` file (what it does, what it needs, what it's built with):
`source` says where it comes from (address and sha256 checksum; "unpinned" until the first build prints it), `build` says how it's built.
`make.sh` builds them in order into one bootable ISO. Swap a piece by changing its folder.

Version 1 is the bare start: it boots to a shell.

| Piece | What it does (pieces.txt) | Now |
|---|---|---|
| linux | F2 talk to the hardware | Linux, drivers for the Dell and the Asus built in |
| firmware | F3 chip firmware | only the Wi-Fi, graphics and network files those laptops need |
| busybox | F10 commands and shell, F6 starting services, F12 devices | BusyBox, built with musl (F9) |
| curl | F41 downloads, F33 trusted websites | curl, static, with the website certificates |
| doas | F30 admin commands | OpenDoas |
| mask | F45-F49 the map and saves | Mask, built with musl |
| carapace | tasks from Claude, reports, carapace-update | Carapace Scavenger, static |
| root | F5 opening the system, F40 network (cable and phone tethering), glue | `init`, `net-up`, `/etc`: ours |

Boot: Limine (F1), built from source. Install: `golem-install DISK` (erases it, only after you type ERASE).
Wi-Fi: `wifi scan`, `wifi join NAME`. Programs start in their rooms: `/rooms` comes first in PATH. Everything runs from memory: nothing on the laptop's disk is touched.
Built on GitHub: Actions → "Golem from scratch". The ISO appears under Releases as `scratch-N`.
