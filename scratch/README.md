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

It boots to the desktop (Lantern) on screen 1, or a shell when there's no graphics chip.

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
| musl | F9 the C library: loader for programs using shared pieces; headers and libc.a for the compiler | musl, from source |
| wayland, mesa | L10, F15 the desktop's talking and drawing (shared by Lantern and Needle) | Wayland; Mesa 24.0 (iris + softpipe, no LLVM) |
| xkeyboard-config, fonts | F58 keyboard layouts, F56 letters | xkeyboard-config, DejaVu |
| lantern | F67 F68 F75 the desktop, the sand menu, settings | your lantern-menu repo, as it is; wlroots, SDL3, libinput … baked in |
| needle | F69 F70 F72 notepad, terminal, folder tree | your needle-terminal repo, as it is; SDL3 and Lua baked in |
| alsa-lib, alsa-utils | F17 F25 sound, volume (`amixer`) | ALSA |
| nftables | F34 firewall: nothing comes in unasked (`/etc/golem/firewall.nft`) | nftables, static |
| microcode | F4 Intel processor fixes, loaded first | Intel's files (closed) |
| grim, wl-clipboard | F62 screenshots, F61 copy and paste (`wl-copy`, `wl-paste`) | grim, wl-clipboard |
| smartmontools | F27 disk health (`smartctl -a /dev/sda`) | smartctl, static |
| *not on the ISO* (`mask get NAME`): gcc, binutils, make, linux-headers | T1 T2 the compiler: then `mask get NAME --here` builds on the laptop | GCC 15, binutils, GNU make |
| *not on the ISO*: qemu | F37 sealed rooms: `mask room SAVE` | QEMU, x86_64 only, static |

**Parts** (`parts/NAME`): libraries baked inside a piece (wlroots, SDL3, libinput, GLib …), built once while
building. They're not separate files on the system; each piece's note lists its parts with their source
(`part: NAME VERSION SOURCE FINGERPRINT`).

Start-up glue (`root/etc/golem/start`, `inittab`): zram extra memory (F14), the firewall, logs in
`/data/busybox/messages` (F52 F53), scheduled jobs (`etc/golem/crontabs`, F54), low-battery warning (F20),
lid closed → sleep (F18), USB sticks open at `/run/media/NAME` (F26), time zone IST. The desktop starts on
screen 1 when there's a graphics chip.

Boot: Limine (F1), built from source. Install: `golem-install DISK` (erases it, only after you type ERASE).
Wi-Fi: `wifi scan`, `wifi join NAME`. Programs start in their rooms: `/rooms` comes first in PATH. Everything runs from memory: nothing on the laptop's disk is touched.
Built on GitHub: Actions → "Golem from scratch". The ISO appears under Releases as `scratch-N`.

## Decisions made while building batches 1–4 (20 Dec 2026)
- **Mesa is one shared piece** (with `wayland` and `musl`'s loader), not a copy inside each program: Mesa finds
  its drivers in a fixed folder, so copies would need wrapper scripts and double the memory. `mask breaks mesa`
  shows who uses it. Every other library is baked inside the program that uses it (its "parts").
- **Mesa 24.0.9, pinned**: from 24.1 on, building the Intel driver needs LLVM and libclc.
- **Lantern and Needle are built from their repos as they are.** The desktop starts on screen 1 when there's a
  graphics chip; quit it for a shell.
- **The compiler and QEMU aren't on the ISO** (Golem runs from memory; the Dell has 4 GB). `mask get gcc`,
  `mask get qemu` fetch them with what they need.
- **QEMU rooms show in the terminal** for now (`display = none`).
- **Not built yet:** Bluetooth (needs D-Bus and GLib), webcam app, PDFs, video, internet clock (no time sync, as
  decided for Shilp), NVIDIA driver.
