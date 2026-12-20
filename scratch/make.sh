#!/bin/sh
# make.sh: the glue. Builds every piece (pieces/NAME: source, build, about) into its own folder,
# /pieces/NAME-VERSION, writes its note (/pieces/NAME-VERSION/piece), links its files into place,
# then checks the map: every link points to a piece that's here, and no file is off the map.
# Runs in Alpine Linux (musl), on GitHub. A download that isn't pinned yet is printed as  PIN: name sum.
#   sh make.sh                 everything, one piece after another
#   sh make.sh build NAME …    only these pieces (GitHub runs several of these side by side)
#   sh make.sh assemble        the rest, once every piece is built: notes, links, the map check, the image
# HOW THIS FILE FITS IN (added notes, plain words):
# - Who runs it: GitHub's build (the workflow in .github) runs it inside an Alpine Linux box. You can also run it
#   yourself in Alpine. Nothing here runs on the laptop; it only MAKES the files that go on the pendrive.
# - What it reads: pieces/NAME/ (one recipe folder per program: "source" says where to download it, "build" says
#   how to compile it, "about" says what it is, what it needs and whether it goes on the pendrive),
#   parts/NAME/ (libraries baked inside a piece), and root/ (Golem's own files: /etc/golem/*, /bin/wifi …,
#   which become the piece called "glue").
# - What it makes: out/root (the whole system as a folder), out/boot/initramfs.gz (that folder packed into the
#   one file the kernel unpacks into memory at start-up), and out/pieces/*.tar.gz (each piece on its own, for
#   "mask get NAME").
# - The steps, in order: install the build tools -> build every piece (step 1) -> write each piece's note
#   (step 2) -> make the "doors" for rooms -> link every file into place (step 3) -> make the data folders
#   (step 4) -> let Mask check the map (step 5) -> pack each piece and the start-up image (step 6).
# "set -eu" below: -e = stop the whole build at the first command that fails (so a broken piece can't sneak
# onto the pendrive); -u = using a variable that was never set is an error too (catches typos).
set -eu
# Where things go. HERE = the scratch folder this file is in. OUT = everything made (kept). WORK = scratch space
# (thrown away). ROOT = the future "/" of Golem. PIECES = ROOT/pieces, where each piece gets its own folder.
HERE=$(cd "$(dirname "$0")" && pwd); OUT=$HERE/out; WORK=$HERE/work; ROOT=$OUT/root; PIECES=$ROOT/pieces
STATE=$OUT/state                 # what each build tells the notes: its folder, source, parts
export OUT HERE STATE
# The first word you type after make.sh is the MODE (all, build or assemble); with nothing typed it's "all".
# "shift" then drops that word, so "$*" is just the piece names (for build NAME …).
MODE=${1:-all}; [ $# -gt 0 ] && shift
# apk add: install the tools needed to compile everything (compilers, build systems, libraries' headers).
# -q = quiet. These are Alpine's packages, used only while building; none of them end up on Golem.
# NOTE: the next line is part of this same command (the line above ends with a backslash), so no comment
# can go between them.
apk add -q bash build-base openssl-dev openssl-libs-static zlib-static lzo-dev zstd-dev zstd-static pkgconf libnl3-dev libnl3-static clang lld llvm nasm mtools ncurses-dev ncurses-static ca-certificates linux-headers bc bison flex perl elfutils-dev xz curl git cpio diffutils findutils tar bzip2 \
    meson ninja cmake python3 py3-mako py3-yaml py3-packaging gettext m4 autoconf automake libtool texinfo unzip patch rsync coreutils
# Start clean: unless we're assembling (which needs the pieces built earlier), throw away the old output.
# WORK is always thrown away. Then make the empty folders the later steps write into.
[ "$MODE" = assemble ] || rm -rf "$OUT"
rm -rf "$WORK"; mkdir -p "$OUT/boot" "$PIECES" "$WORK/logs" "$STATE"
printf 'retry = 6\nretry-all-errors\nretry-delay = 10\nconnect-timeout = 20\n' > "$HOME/.curlrc"     # downloads try again when a site hiccups
# ORDER matters: a piece listed later may need a piece listed earlier (for example lantern needs mesa and
# wayland, which come before it). "glue" (Golem's own files from root/) and "linux" (the kernel) come last.
# To add a new program: make pieces/NAME/ and add NAME here.
# The order pieces are built in. Pieces whose about says  on-iso: no  are built and published for  mask get NAME,
# but aren't on the pendrive image (the compiler and QEMU: big, and Golem runs from memory).
ORDER="firmware wireless-regdb microcode busybox certificates curl btrfs-progs util-linux wpa-supplicant limine doas mask carapace
       musl wayland mesa xkeyboard-config fonts alsa-lib lantern needle alsa-utils nftables grim wl-clipboard smartmontools
       linux-headers binutils make gcc qemu glue linux"
# Parts: libraries baked inside a piece (wlroots, SDL3 …), built once into SYS (a folder used only while
# building, never on the system). Each piece's note lists the parts inside it, with their source.
SYS=$WORK/sys; export SYS
export PKG_CONFIG_PATH="$SYS/lib/pkgconfig:$SYS/share/pkgconfig"

# fetch NAME [RECIPE-FOLDER] [WORK-FOLDER]
# Downloads one piece's (or part's) source code, following the first line of its "source" file, and sets:
#   VER = its version (used in the folder name, e.g. curl-8.17.0), SRC = where it came from,
#   SUM = its fingerprint (sha256 checksum or git commit), so the note can prove what was used.
# The first word of the source line decides how:
#   release / latest / latest-stable: first look up the newest download address, then carry on as a normal
#      download (marked "unpinned", so its checksum is printed as PIN: … instead of checked)
#   git    : clone that branch or tag
#   files  : download a list of single files (listed under the first line)
#   local  : nothing to download, the files are already in this repo (that's how "glue" works)
#   alpine : take Alpine's own package as it is
#   anything else: it's a download address followed by the expected checksum.
fetch() {                       # get a piece's source into $WORK/NAME/src; sets VER, SRC and SUM for its note
    name=$1; recipe=${2:-$HERE/pieces/$name}; dir=${3:-$WORK/$name}; mkdir -p "$dir/src"; SUM=-
    # "set --" replaces $1 $2 $3 … with the words of the source file's first line, e.g.  $1=git $2=ADDRESS $3=TAG.
    set -- $(head -1 "$recipe/source")
    if [ "$1" = release ]; then                 # the newest release from a releases address: release API-URL FILE-PATTERN
        set -- "$(curl -fsSL "$2" | grep -o "https://[^\"]*/$3" | head -1)" unpinned
    elif [ "$1" = latest ]; then                  # the newest release in a download folder: latest FOLDER NAME-
        set -- "$2$(curl -fsSL "$2" | grep -oE "$3[0-9.]*\.tar\.(xz|gz)" | sort -uV | tail -1)" unpinned
    elif [ "$1" = latest-stable ]; then           # Linux: the newest stable release from kernel.org
        set -- "$(curl -fsSL https://www.kernel.org/releases.json | tr ',' '\n' | grep -o 'https://cdn.kernel.org[^"]*linux-[0-9.]*\.tar\.xz' | head -1)" "$2"
    fi
    # Now $1 is the kind of source (or a download address) and $2/$3 are its details.
    case "$1" in
    git)    git -c advice.detachedHead=false clone -q --depth 1 --branch "$3" "$2" "$dir/src"
            SRC=$2; SUM="git $(git -C "$dir/src" rev-parse HEAD)"; VER="git-$(git -C "$dir/src" rev-parse --short HEAD)"
            # If the git tag looks like a version (has a digit and a dot, e.g. v1.2.3), use it as the version
            # (the sed drops letters in front, so v1.2.3 becomes 1.2.3). Otherwise the version stays git-COMMIT.
            case "$3" in *[0-9]*.*) VER=$(echo "$3" | sed 's/^[^0-9]*//');; esac;;      # a release tag: its version
    # "files": each line after the first is "FILE [WHERE-IT-GOES]". A file that can't be downloaded is only
    # reported as MISSING; the build does not stop here (the piece's own build will fail later if it needs it).
    # The version is today's date, and the fingerprint is one checksum over all the files together.
    files)  tail -n +2 "$recipe/source" | while read -r f to; do   # where it is, where it goes
                [ -n "$f" ] && { curl -fsSL --create-dirs -o "$dir/src/${to:-$f}" "$2/$f" || echo "MISSING: $f"; }; done
            SRC="$2 (the files listed in its source file)"; VER=$(date +%Y%m%d)
            SUM="sha256 $(cd "$dir/src" && find . -type f | sort | xargs cat | sha256sum | cut -d' ' -f1) (all files)";;
    local)  SRC="golem repo: scratch/$2"; VER="git-$(git -c safe.directory='*' -C "$HERE" rev-parse --short HEAD 2>/dev/null || echo local)";;
    alpine) VER=$(apkver "$2"); SRC="Alpine package $2";;
    # A plain download: get the archive, compute its checksum, and compare it to the one written in the source file.
    # If they differ, stop the whole build: the file isn't the one we tested (it may have been changed or broken).
    # "unpinned" means no checksum is written yet: print it (PIN: name sum) so it can be copied into the source file.
    # The version is guessed from the file name: curl-8.17.0.tar.xz -> 8.17.0.
    # Then unpack it into src (--strip-components=1 drops the archive's own top folder).
    *)      curl -fsSL -o "$dir/archive" "$1"
            sum=$(sha256sum "$dir/archive" | cut -d' ' -f1); SRC=$1; SUM="sha256 $sum"
            VER=$(basename "$1" | sed -E 's/\.tar\..*$//; s/^[^0-9]*-v?([0-9])/\1/')
            if [ "$2" = unpinned ]; then echo "PIN: $name $sum"
            elif [ "$2" != "$sum" ]; then echo "$name: checksum doesn't match: refusing it"; exit 1; fi
            tar -xf "$dir/archive" -C "$dir/src" --strip-components=1; rm -f "$dir/archive";;
    esac
}

# part NAME …: build each part (a library baked inside a piece) only once per build, even if several pieces
# ask for it. WORK/parts.done remembers which parts are built ("name version source fingerprint").
# Each part is built in brackets ( … ), a separate copy of the shell, so its cd and settings don't leak out.
# If its build fails, the "trap … EXIT" prints the end of its log before stopping; on success the trap is
# removed and the part is added to parts.done. Its source is then deleted to save disk space.
# Either way, the part's line is added to the current piece's ".extra" file, so the piece's note lists it.
# Depends on: PIECE being set (the piece being built right now), set in step 1 below.
part() {                        # part NAME …: build parts (scratch/parts/NAME) once into $SYS, and note them for this piece
    for p in "$@"; do
        if ! grep -q "^$p " "$WORK/parts.done" 2>/dev/null; then
            echo "   part $p"
            ( fetch "$p" "$HERE/parts/$p" "$WORK/parts/$p"
              trap 'tail -60 "$WORK/logs/part-$p.log"; echo "part $p failed (above: the end of its log)"' EXIT
              cd "$WORK/parts/$p/src"; . "$HERE/parts/$p/build" > "$WORK/logs/part-$p.log" 2>&1
              trap - EXIT
              echo "$p $VER $SRC $SUM" >> "$WORK/parts.done" )
            rm -rf "$WORK/parts/$p"
        fi
        grep "^$p " "$WORK/parts.done" | sed 's/^/part: /' >> "$STATE/$PIECE.extra"
    done
}

# Small helpers:
# apkver NAME   : the version of an installed Alpine package (read from Alpine's own list), without its -rN ending.
# about NAME KEY: one line from pieces/NAME/about, e.g.  about curl needs  ->  the names after "needs: ".
# folder_of NAME: the folder a piece was built into (e.g. curl-8.17.0), read from the state files step 1 writes.
# built_with NAME: the Alpine tools (with versions) a piece's about says it was compiled with.
apkver() { awk -v p="$1" '/^P:/ { n = substr($0, 3) } /^V:/ && n == p { sub(/-r[0-9]+$/, "", $0); print substr($0, 3); exit }' /lib/apk/db/installed; }
about() { sed -n "s/^$2: //p" "$HERE/pieces/$1/about"; }          # one line of a piece's about file
folder_of() { cat "$STATE"/folders-* 2>/dev/null | awk -v n="$1" '$1 == n { print $2 }'; }
built_with() {                  # Alpine package names -> name-version, as the borrowed compiler had them
    for p in $(about "$1" built-with); do
        v=$(apkver "$p"); printf '%s ' "$p${v:+-$v}"
    done
}

# 1. Build each piece into its own folder.
# Pieces whose about says "on-iso: no" (the compiler, QEMU …) are built into OFF, not into the pendrive's
# system; they're only published for "mask get NAME".
OFF=$OUT/off-iso; mkdir -p "$OFF"
on_iso() { [ "$(about "$1" on-iso)" != no ]; }
home_of() { if on_iso "$1"; then echo "$PIECES"; else echo "$OFF"; fi; }   # where a piece's folder is made
# Which pieces to build now: all of ORDER, only the ones named (build NAME …), or none (assemble).
# Anything else typed: print how to use it and stop.
case "$MODE" in all) BUILD=$ORDER;; build) BUILD=$*;; assemble) BUILD=;; *) echo "make.sh: all, build NAME …, or assemble"; exit 1;; esac
# For each piece: download it, make its folder (NAME-VERSION), then run its recipe (pieces/NAME/build) inside
# its source folder. DEST and PIECE are exported so the recipe knows where to install and who it is.
# All the recipe's output goes into a log; if the recipe fails, the trap shows the last 80 lines of that log
# and (because of set -e) the whole build stops. After success: show any "part"/"PIN:" lines from the log,
# remember the folder and the source (in STATE, for step 2), and delete the source to free disk space.
for name in $BUILD; do
    echo "== $name"; fetch "$name"
    DEST=$(home_of "$name")/$name-$VER; PIECE=$name; export DEST PIECE; mkdir -p "$DEST"
    trap 'tail -80 "$WORK/logs/$name.log"; echo "$name failed (above: the end of its build log)"' EXIT
    (cd "$WORK/$name/src" && . "$HERE/pieces/$name/build") > "$WORK/logs/$name.log" 2>&1
    trap - EXIT
    grep -h '^ *part \|^PIN:' "$WORK/logs/$name.log" || true
    echo "$name $name-$VER" > "$STATE/folders-$name"
    printf 'source: %s\nfingerprint: %s\n' "$SRC" "$SUM" > "$STATE/$name.from"
    rm -rf "$WORK/$name"                       # its source isn't needed any more (GitHub's disk is small)
done
# In "build" mode we stop here: GitHub builds pieces in several jobs side by side, then one last job runs
# "make.sh assemble" with all the built pieces, which does everything below.
[ "$MODE" = build ] && exit 0                  # the rest waits for every piece (make.sh assemble)

# The note (the file called "piece" inside each piece's folder) is what Mask reads to know what a piece is,
# where it came from and what it needs. "needs" names from about are turned into real folder names; a name
# that wasn't built stays a plain name, which Mask's map check (step 5) then reports as MISSING.
# 2. Each piece's note. Needs are names in about; here they become the folders that were built.
for name in $ORDER; do
    f=$(folder_of "$name"); needs=
    for n in $(about "$name" needs); do x=$(folder_of "$n"); needs="$needs ${x:-$n}"; done   # unknown: stays a name (MISSING)
    { echo "name: $name"; echo "version: ${f#"$name"-}"; echo "what: $(about "$name" what)"
      cat "$STATE/$name.from"
      echo "built-with: $(built_with "$name")$(sed -n 's/^built-with: \(.*\)\.tar\.xz$/\1 (built from source with it)/p' "$STATE/$name.extra" 2>/dev/null)"
      echo "built-on: github"
      echo "needs:$needs"
      grep '^part: ' "$STATE/$name.extra" 2>/dev/null | sort -u     # parts baked inside it: name version source fingerprint
    } > "$(home_of "$name")/$f/piece"
done
# pieces.conf: one line per piece that's on the pendrive. It is written INSIDE the glue piece's folder, so it
# counts as glue's file (no stray). Order: name, version, folder, where it was built, the source address.
# What's on the system and where it comes from: /etc/mask/pieces.conf (part of glue, so it's on the map too).
G=$PIECES/$(folder_of glue); mkdir -p "$G/etc/mask"
{ echo "# pieces.conf: name  version  folder  built-on  source"
  for name in $ORDER; do on_iso "$name" || continue; f=$(folder_of "$name"); echo "$name ${f#"$name"-} $f github $(sed -n 's/^source: //p' "$PIECES/$f/piece" | cut -d' ' -f1)"; done
} > "$G/etc/mask/pieces.conf"
# The seed: a note-only "piece" saying which Alpine compiler built everything (for the record). It has no files,
# so nothing gets linked from it.
# The seed: the borrowed compiler that built every piece. Not on this system, but on the map.
SEED=$PIECES/seed-alpine-$(cat /etc/alpine-release); mkdir -p "$SEED"
{ echo "name: seed"; echo "version: alpine-$(cat /etc/alpine-release)"
  echo "what: the borrowed compiler that built every piece (it isn't on this system)"
  echo "source: Docker image alpine (on GitHub)"; echo "fingerprint: -"
  echo "built-with: $(for p in gcc musl binutils make; do printf '%s-%s ' "$p" "$(apkver "$p")"; done)"; echo "needs:"
} > "$SEED/piece"

# Doors: a piece "rooms" with a door for every program that lives in a room: /rooms/curl -> Mask, which
# runs curl in its room. /rooms comes first in PATH, so typing curl means curl in its room.
# How it works: ask Mask which programs have a room (mask rooms), keep only lines like "NAME: …", and for every
# program file in that piece's bin folder make a link /rooms/PROGRAM -> /pieces/MASK/bin/mask.
# When you run /rooms/curl, Mask starts, sees it was called as "curl", and runs the real curl inside its room.
# MASK_CONF points Mask at a small temporary settings file (rooms.conf in WORK) because the real system isn't
# running yet; we're building it in a folder.
# Then the "rooms" piece gets its own note, and /data/rooms is made.
MF=$(folder_of mask); RD=$PIECES/rooms-1; mkdir -p "$RD/rooms"
printf 'pieces = %s\nrooms = %s/etc/mask/rooms.conf\n' "$PIECES" "$PIECES/$MF" > "$WORK/rooms.conf"
MASK_CONF=$WORK/rooms.conf "$PIECES/$MF/bin/mask" rooms | grep -v 'no room' | awk 'NF > 1 && $2 ~ /:$/ { print $1 }' |
while read -r name; do
    f=$(folder_of "$name"); [ -n "$f" ] && [ -d "$PIECES/$f/bin" ] || continue
    for b in "$PIECES/$f"/bin/*; do ln -s "/pieces/$MF/bin/mask" "$RD/rooms/${b##*/}"; done
done
{ echo "name: rooms"; echo "version: 1"; echo "what: doors: /rooms/NAME starts NAME in its room (Mantle of Lies)"
  echo "source: made by the glue (scratch/make.sh)"; echo "fingerprint: -"; echo "built-with: "; echo "needs: $MF"; } > "$RD/piece"
mkdir -p "$ROOT/data/rooms"

# For every file in every piece (except its note), make a link at the same path in ROOT pointing back into
# /pieces/FOLDER/… . If something is already at that path, two pieces want the same file: stop the build
# (and say which), because Golem never lets one piece silently overwrite another.
# The links point at /pieces/… as seen from the FINISHED system, so they don't work on the build machine itself.
# 3. Link every piece's files into place: /bin/curl -> /pieces/curl-8.17.0/bin/curl. Two pieces can't own one path.
for d in "$PIECES"/*/; do
    f=$(basename "$d")
    (cd "$d" && find . ! -type d ! -path ./piece) | sed 's|^\./||' | while read -r rel; do
        [ -e "$ROOT/$rel" ] || [ -L "$ROOT/$rel" ] && { echo "two pieces want /$rel (one is $f)"; exit 1; }
        mkdir -p "$(dirname "$ROOT/$rel")"; ln -s "/pieces/$f/$rel" "$ROOT/$rel"
    done
done
# Empty folders the running system fills: /dev (devices), /proc and /sys (the kernel's live info),
# /run and /tmp (temporary, in memory), /root (the admin's home).
mkdir -p "$ROOT/dev" "$ROOT/proc" "$ROOT/sys" "$ROOT/run" "$ROOT/tmp" "$ROOT/root"   # made while running: empty here

# Every piece on the pendrive gets /data/NAME (its own place to write). /shared/… folders are the ones
# rooms.conf lists after "folders = " (e.g. documents); every room may use those.
# 4. Each piece's own data folder, and the one shared folder (the list is in rooms.conf).
for name in $ORDER; do if on_iso "$name"; then mkdir -p "$ROOT/data/$name"; fi; done
for f in $(sed -n 's/^folders = //p' "$PIECES/$(folder_of mask)/etc/mask/rooms.conf"); do mkdir -p "$ROOT/shared/$f"; done

# If either check fails, Mask exits with an error, and set -e stops the build: a broken map never ships.
# 5. Check the map with Mask itself: no strays, and every link points to a piece that's here.
MASK="$PIECES/$(folder_of mask)/bin/mask"
printf 'from = %s\n' "$ROOT" > "$WORK/mask.conf"
MASK_CONF=$WORK/mask.conf "$MASK" strays         # stops the build if a file belongs to no piece
MASK_CONF=$WORK/mask.conf "$MASK" map            # stops the build if a link is MISSING

# "${d%/*/}" is the folder the piece's folder is in (PIECES or OFF), so the archive holds just NAME-VERSION/.
# pieces.sums lists the checksum of every archive, so "mask get" can check what it downloaded.
# 6. Each piece on its own, for  mask get NAME : NAME-VERSION.tar.gz, and their fingerprints (pieces.sums).
mkdir -p "$OUT/pieces"
for d in "$PIECES"/*/ "$OFF"/*/; do f=$(basename "$d"); tar -czf "$OUT/pieces/$f.tar.gz" -C "${d%/*/}" "$f"; done
(cd "$OUT/pieces" && sha256sum *.tar.gz > pieces.sums)

# The recipes too, so  mask get NAME --here  can build a piece on the laptop (tests read them from the pieces disk).
tar -czf "$OUT/pieces/recipes.tar.gz" -C "$HERE" pieces parts

# The start-up image (initramfs.gz) is two packs glued together:
# 1. a small UNcompressed pack with only the Intel microcode (processor fixes). The kernel reads it very early,
#    before it can unpack anything, so it must come first and not be squeezed.
# 2. the whole system (ROOT), packed with cpio and squeezed with gzip -9. The kernel unpacks it into memory
#    and runs /init from it.
# The microcode is read from the piece itself. If it is missing, the build stops here, so a broken image never ships.
# The start-up image. The processor's microcode goes first, uncompressed, where the kernel looks for it early.
mkdir -p "$WORK/early/kernel/x86/microcode"
cat "$PIECES"/microcode-*/lib/firmware/intel-ucode/* > "$WORK/early/kernel/x86/microcode/GenuineIntel.bin"   # from the piece itself: the links in ROOT point to /pieces, which only exists on Golem
(cd "$WORK/early" && find . | cpio -o -H newc 2>/dev/null) > "$OUT/boot/initramfs.gz"
(cd "$ROOT" && find . | cpio -o -H newc 2>/dev/null | gzip -9) >> "$OUT/boot/initramfs.gz"
# Show the finished start-up files and their sizes, as the last line of the build's output.
ls -lh "$OUT/boot"
