# Golem 4 — the bug log

Every bug found, what caused it and how it was fixed, in plain words. Newest night at the top.

## Night of 20–21 Dec 2026

### Fixed

| # | Where | What went wrong | Why | The fix |
|---|---|---|---|---|
| 1 | Lantern (the desktop) | The desktop didn't start: "symbol not found" for libinput. | libinput's own recipe always makes a separate library file, even when asked for a baked-in one, and that file isn't on Golem. | libinput's pieces are packed into a baked-in library by hand; the Lantern build now stops if Lantern ever needs a file that won't be on Golem. |
| 2 | The compiler (`mask get gcc`) | gcc couldn't find `as` (the assembler). | binutils brought its own `strings`, but BusyBox already owns `/usr/bin/strings`; Mask refused the clash, so binutils never arrived. | binutils leaves `strings` to BusyBox. |
| 3 | Scheduled jobs | crond never ran. | The start-up list pointed at `/sbin/crond`; BusyBox puts it in `/usr/sbin/crond`. | Pointed at the real place. |
| 4 | The test | Logs and jobs were reported missing. | The test ran before logs and jobs are started (it was in the "first, wait for this" group). | The test now runs after them and waits up to 10 s for them. |
| 5 | The build | A run failed after 18 minutes because Mesa's download site was down. | `archive.mesa3d.org` didn't answer; each try waited over 2 minutes. | Mesa comes from its own git home (gitlab.freedesktop.org); downloads give up on a dead site after 20 s and try again. |
| 6 | The build | A download could change under us during the night. | Most downloads weren't pinned to a checksum. | Pinned every fixed download to the checksum of the copy that built fine. (Those that follow "the newest", like util-linux, are kept as they are; GitHub now reuses their last build unless their recipe changes.) |
| 7 | Carapace (`carapace task yes`) | A task could run without being shown to you. | With no copy shown earlier, "yes" downloaded a fresh task and ran it straight away. | A fresh task is now shown and kept, never run, until you've seen it. |
| 8 | Carapace (`carapace-update`) | An older ISO could be saved under a newer version's name. | If the newest release had no ISO, it took the next release's ISO but kept the newest name. | Each release is looked at on its own. |
| 9 | Mask (`mask get`) | An upgrade could leave a piece half-installed. | The old version was removed before checking whether the new files clash with another piece. | Clashes are checked first; if there is one, nothing is changed. |
| 10 | Mask (`mask get`) | An upgrade could stop halfway, silently. | A check written as "X && remove" counted the last "no" as a failure, and the script stops on failures. | Written as "if X, remove". |
| 11 | Mask (`mask hardware`) | On a fresh system the hardware table couldn't be written. | Its folder `/data/mask` didn't exist yet. | It makes the folder first. |
| 12 | Start-up image | Intel's processor fixes (microcode) were never in the start-up image; the file was empty. | It was read through links that point to /pieces, which only exists on Golem itself, not on the build machine, and errors were hidden. | Read straight from the microcode piece; the build stops if it's missing. |
| 13 | Internet at start (`net-up`) | With no internet, start-up waited about 45 s, and the firewall test could leave it off. | The website check ran in the start-up line, and switched the firewall off even with no network. | The check runs in the background; the firewall test only happens when there is a network. |
| 14 | Internet (`net-up`, `wifi`) | The connection could drop after a while on some networks. | The address helper (udhcpc) quit after getting an address, so it never renewed it. | It stays running and renews the address. |
| 15 | `golem-install` | It could erase the pendrive Golem runs from, and failed halfway if the pendrive wasn't found. | No checks before erasing. | It refuses the pendrive itself, and checks the pendrive is there before erasing anything. |
| 16 | `wifi join` | A password under 8 letters failed with no message. | Wi-Fi itself refuses it silently. | It says so, and changes nothing. |
| 17 | Lantern (desktop) | With Num Lock or Caps Lock on, shortcuts (Super+q …) stopped working. | The lock keys counted as extra keys held down. | Lock keys are left out when matching shortcuts. |
| 18 | Lantern (settings) | A live page (e.g. "Networks nearby", every 15 s) wiped a Wi-Fi password while you typed it. | It re-read itself on a timer, typing or not. | It waits while you type in it. |

### Being looked at

- **No internet in the "start" test** (the ISO started the normal way, 2 GB of memory). The next run prints the reason.
  Suspect: memory. At start-up the system sits in memory twice for a moment (see the note in `root/init`).

### Found, not fixed yet (small)

Carapace: two reports in the same second would clash; a value followed by a note on the same line in its settings
takes the note in; `-n` (dry run) is mentioned but has no switch; the screen shows a task raw, so odd control
characters could hide a line.
Mask: `mask breaks gcc` also matches `gcc-toolchain`; `network = no` is only enforced on kernels with Landlock 4 or
newer; `mask -n run` still makes the data folder; `mask run` can pick an older version (curl-10 sorts before curl-9);
a failed source download leaves an empty cache folder that later runs trust.
