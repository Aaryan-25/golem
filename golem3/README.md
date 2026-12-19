# Golem 3

Guix as the mainframe, with **Mask** (saves, sealed rooms, the map), **Lantern** (the menu and FATE) and
**Needle** (the notepad, with the map). Separate from the NixOS Golem in the rest of this repo.

## The pendrive

GitHub builds it: Actions → "Golem 3 pendrive". Each build tests Mask and the installer, builds the ISO,
starts it in a virtual laptop, and publishes it under **Releases** (`golem3-N`).

1. Download `golem3.iso`. If it came in parts, join them: on Windows `copy /b golem3.iso.part-aa + golem3.iso.part-ab golem3.iso`, on Linux `cat golem3.iso.part-* > golem3.iso`.
2. Write it to a USB stick: Rufus on Windows, or `dd if=golem3.iso of=/dev/sdX bs=4M` on Linux.
3. In the BIOS: Secure Boot off, VT-x on. Start from the stick.
4. FATE opens: **INSTALL** → Laptop (dell or asus) → Password → Disks (Enter on one) → type **ERASE**.
   Progress shows below; when it says Done, remove the stick and restart. Log in as `golem`.

Guix's own installer is still on Ctrl+Alt+F1; a shell on Ctrl+Alt+F2. If FATE can't start, the screen says so:
type `sh /etc/golem/golem-install` there instead.

## What's here

| File | What it is |
|---|---|
| `live.scm` | the pendrive: Guix's installer, plus Mask, Lantern and Needle, and FATE on screen 7 |
| `system.scm` | the system golem-install puts on the laptop (becomes `/etc/config.scm`) |
| `golem/packages.scm` | Mask, Lantern and Needle as Guix packages |
| `golem-install` | the installer FATE runs: splits the disk (EFI + btrfs), installs, sets the password, first save |
| `install.conf` | FATE on the pendrive: INSTALL, Disks, Wi-Fi, ABOUT |
| `channels.scm` | Guix plus nonguix (Linux and the Wi-Fi firmware) |
| `tests/install.sh` | golem-install on a pretend disk |

Firmware is only what the two laptops need (Intel Wi-Fi and Bluetooth, Intel graphics, MediaTek Wi-Fi, Realtek).
