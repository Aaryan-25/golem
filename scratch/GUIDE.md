# Golem 4 — the guide

How to get Golem 4 onto a pendrive, start it, and use it day to day. Plain words, one job per section.
(How it's built is in `README.md`; every bug found and fixed is in `BUGS.md`.)

---

## 1. Get the ISO

1. Open **github.com/Aaryan-25/golem → Releases**.
2. Take the newest release named **scratch-N** (the biggest N). Download `golem-scratch.iso`.
3. The release also lists the ISO's fingerprint (sha256). It's what `carapace-update` checks for you later.

## 2. Put it on a pendrive

Everything on the pendrive is erased.

- **From Windows:** Rufus → pick the pendrive → SELECT the ISO → if Rufus asks, choose **"Write in DD Image mode"** → START.
- **From Linux (or Golem itself):** find the stick with `lsblk` (e.g. `/dev/sdb`), then
  `dd if=golem-scratch.iso of=/dev/sdb bs=4M && sync` — be sure it's the stick, not the laptop's disk.

## 3. Start from it

- **Dell Latitude 3180:** switch on, tap **F12**, choose the USB stick. (If it isn't listed: F2 → Boot Sequence →
  add a boot entry for the stick's `EFI/BOOT/BOOTX64.EFI`, as you did for GOLEM2.0.)
- **Asus TUF F15:** switch on, tap **Esc** (or F8), choose the USB stick.
- The Limine menu shows for 3 seconds, then Golem starts. **Nothing on the laptop's disk is touched**: Golem runs
  entirely from memory, and your saves live in memory too (until you install it, section 9).

What you'll see: with a graphics chip, the **Lantern desktop** on screen 1 (the sand menu). Quit it for a shell.
Screens 2 and 3 have shells too: **Ctrl+Alt+F2**, **Ctrl+Alt+F3**. Every shell starts with a short list of commands.

## 4. Internet

- **Cable or phone USB tethering:** plug it in before starting; Golem finds it by itself.
- **Wi-Fi:**
  - `wifi scan` — the networks nearby
  - `wifi join NAME` — asks for the password (nothing shows while you type), then joins. It's remembered.
  - `wifi status` — connected or not
- Nothing comes in that you didn't ask for (the firewall). Going out is allowed. `nft list ruleset` shows the rules;
  they live in `/etc/golem/firewall.nft`.

## 5. The desktop and the notepad

- `lantern` — the desktop (if you left it). Its sand menu holds SETTINGS.
- `needle` — the notepad, inside the desktop.
- Screenshots: `grim picture.png`. Copy and paste between programs: `wl-copy`, `wl-paste`.
- Sound: `amixer set Master 50%`.

## 6. Saves (Mask)

A save is a copy of the whole system you can go back to, like a game save.

| You want to | Type |
|---|---|
| make a save | `mask -y save NAME` |
| see every save | `mask list` |
| see what changed since a save | `mask changes NAME` |
| start a save next time (installed Golem) | `mask load NAME` |
| remove a save | `mask delete NAME` |
| one save's details | `mask info NAME` |

## 7. Rooms (what a program may touch)

- Every program starts in its **room**: it can only write in its own folder `/data/NAME` and the shared folder
  `/shared`. Anything else is refused, and the refusal is logged.
- `mask rooms` — every program's room. `mask refused` — the newest refusals.
- The rules are in `/etc/mask/rooms.conf` (Mantle of Lies).
- **Sealed rooms:** `mask get qemu`, then `mask room SAVE` starts a save as a separate, sealed computer.
  Throw it away afterwards; nothing it does reaches the real system.

## 8. The map (Where is my eye?)

Every file belongs to a piece, and every piece lives in its own folder `/pieces/NAME-VERSION/`.

| You want to | Type |
|---|---|
| know what a file is and where it came from | `mask where FILE` |
| see every program, biggest first | `mask map` |
| see every piece of the OS | `mask pieces` |
| know what breaks if a piece is swapped | `mask breaks NAME` |
| find files no piece owns | `mask strays` |
| get a program's source code | `mask source FILE` |
| see the hardware, and which drivers work | `mask hardware` |

## 9. Install Golem onto a laptop's disk

Only when you're ready: **this erases that disk.**

1. Start Golem from the pendrive.
2. `golem-install` — lists the disks with their sizes.
3. `golem-install /dev/DISK` — type **ERASE** to go on.
4. Take out the pendrive and restart. Golem starts from the disk, as the save **mainframe**.
5. To start another save next time: `golem-boot-next NAME`.

## 10. More programs, and the compiler

- `mask get NAME` brings a piece built on GitHub (e.g. `mask get gcc`, `mask get qemu`).
- `mask get gcc` brings the compiler; then `mask get NAME --here` builds a piece on this laptop instead.

## 11. Updates and tasks from Claude (Carapace)

- `carapace-update` — finds the newest Golem on GitHub, checks its fingerprint and keeps it if you say y.
  Then write it to the pendrive (section 2).
- `doas carapace task` — gets the next task Claude prepared, **shows you all of it**, and runs it only if you type
  `y`. The result goes back to GitHub as a report.

## 12. When something goes wrong

- **Logs:** `tail /data/busybox/messages`.
- **Refused by a room:** `mask refused` shows what was blocked; change the room in `/etc/mask/rooms.conf`.
- **No internet:** `wifi status`; `ip addr` (do you have an address?); try a cable or phone tethering.
- **Desktop doesn't start:** run `lantern` from a shell; its message says why.
- **Something broke after a change:** go back to a save (`mask load NAME`, installed Golem) or just restart from
  the pendrive — everything in memory starts fresh.
- **A device doesn't work:** `mask hardware` says whether Golem has its driver.
- Switch off: `poweroff`.
