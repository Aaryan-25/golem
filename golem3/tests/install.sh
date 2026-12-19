#!/bin/sh
# install.sh: golem-install on a pretend 2 GB disk, everything but the Guix part (--no-init).
# Needs root, parted, dosfstools, btrfs-progs, and mask on the PATH. Run: sudo sh tests/install.sh
set -u
cd "$(dirname "$0")/.."
T=$(mktemp -d); IMG=$T/disk.img
truncate -s 2G "$IMG"; D=$(losetup -fP --show "$IMG") || { echo "no loop device"; exit 1; }
trap 'umount -R /mnt 2>/dev/null; losetup -d "$D"; rm -rf "$T"' EXIT
# A kernel without vfat (some containers) can't mount the EFI part: stand in for that one mount.
if ! grep -qw vfat /proc/filesystems && ! modprobe vfat 2>/dev/null; then
    mkdir -p "$T/bin"; printf '#!/bin/sh\ncase "$*" in *p1*) mkdir -p "$2"; exit 0;; esac\nexec /usr/bin/mount "$@"\n' > "$T/bin/mount"
    chmod +x "$T/bin/mount"; PATH=$T/bin:$PATH
fi
export GOLEM_ALLOW_LOOP=1 GOLEM_ETC=$PWD
passed=0; failed=0
expect() { want=$1; shift; out=$("$@" 2>&1)
    if printf '%s' "$out" | grep -qF -- "$want"; then passed=$((passed+1)); else failed=$((failed+1)); printf 'FAILED: %s\n  wanted: %s\n  got: %s\n' "$*" "$want" "$out"; fi; }

expect "action|$D|2G"             sh golem-install --rows
expect "choose the laptop"        sh golem-install mac "$D" ERASE
expect "type ERASE"               sh golem-install dell "$D" erase
expect "isn't a disk you can"     sh golem-install dell /dev/null ERASE
expect "7/7 Done"                 sh golem-install asus "$D" ERASE --no-init
mount "${D}p2" /mnt
expect "golem-asus"               cat /mnt/etc/config.scm
expect "$(blkid -s UUID -o value "${D}p2")" cat /mnt/etc/config.scm
expect "mainframe"                ls /mnt/saves
expect "btrfs"                    blkid -s TYPE -o value "${D}p2"
expect "vfat"                     blkid -s TYPE -o value "${D}p1"
umount -R /mnt
echo "$passed passed, $failed failed (golem-install on a pretend disk)"
[ "$failed" -eq 0 ]
