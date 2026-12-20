#!/bin/sh
# make.sh: the glue. Builds every piece (pieces/NAME: source, build, about) into its own folder,
# /pieces/NAME-VERSION, writes its note (/pieces/NAME-VERSION/piece), links its files into place,
# then checks the map: every link points to a piece that's here, and no file is off the map.
# Runs in Alpine Linux (musl), on GitHub. A download that isn't pinned yet is printed as  PIN: name sum.
#   sh make.sh                 everything, one piece after another
#   sh make.sh build NAME …    only these pieces (GitHub runs several of these side by side)
#   sh make.sh assemble        the rest, once every piece is built: notes, links, the map check, the image
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); OUT=$HERE/out; WORK=$HERE/work; ROOT=$OUT/root; PIECES=$ROOT/pieces
STATE=$OUT/state                 # what each build tells the notes: its folder, source, parts
export OUT HERE STATE
MODE=${1:-all}; [ $# -gt 0 ] && shift
apk add -q bash build-base openssl-dev openssl-libs-static zlib-static lzo-dev zstd-dev zstd-static pkgconf libnl3-dev libnl3-static clang lld llvm nasm mtools ncurses-dev ncurses-static ca-certificates linux-headers bc bison flex perl elfutils-dev xz curl git cpio diffutils findutils tar bzip2 \
    meson ninja cmake python3 py3-mako py3-yaml py3-packaging gettext m4 autoconf automake libtool texinfo unzip patch rsync coreutils
[ "$MODE" = assemble ] || rm -rf "$OUT"
rm -rf "$WORK"; mkdir -p "$OUT/boot" "$PIECES" "$WORK/logs" "$STATE"
printf 'retry = 6\nretry-all-errors\nretry-delay = 10\nconnect-timeout = 20\n' > "$HOME/.curlrc"     # downloads try again when a site hiccups
# The order pieces are built in. Pieces whose about says  on-iso: no  are built and published for  mask get NAME,
# but aren't on the pendrive image (the compiler and QEMU: big, and Golem runs from memory).
ORDER="firmware wireless-regdb microcode busybox certificates curl btrfs-progs util-linux wpa-supplicant limine doas mask carapace
       musl wayland mesa xkeyboard-config fonts alsa-lib lantern needle alsa-utils nftables grim wl-clipboard smartmontools
       linux-headers binutils make gcc qemu glue linux"
# Parts: libraries baked inside a piece (wlroots, SDL3 …), built once into SYS (a folder used only while
# building, never on the system). Each piece's note lists the parts inside it, with their source.
SYS=$WORK/sys; export SYS
export PKG_CONFIG_PATH="$SYS/lib/pkgconfig:$SYS/share/pkgconfig"

fetch() {                       # get a piece's source into $WORK/NAME/src; sets VER, SRC and SUM for its note
    name=$1; recipe=${2:-$HERE/pieces/$name}; dir=${3:-$WORK/$name}; mkdir -p "$dir/src"; SUM=-
    set -- $(head -1 "$recipe/source")
    if [ "$1" = release ]; then                 # the newest release from a releases address: release API-URL FILE-PATTERN
        set -- "$(curl -fsSL "$2" | grep -o "https://[^\"]*/$3" | head -1)" unpinned
    elif [ "$1" = latest ]; then                  # the newest release in a download folder: latest FOLDER NAME-
        set -- "$2$(curl -fsSL "$2" | grep -oE "$3[0-9.]*\.tar\.(xz|gz)" | sort -uV | tail -1)" unpinned
    elif [ "$1" = latest-stable ]; then           # Linux: the newest stable release from kernel.org
        set -- "$(curl -fsSL https://www.kernel.org/releases.json | tr ',' '\n' | grep -o 'https://cdn.kernel.org[^"]*linux-[0-9.]*\.tar\.xz' | head -1)" "$2"
    fi
    case "$1" in
    git)    git -c advice.detachedHead=false clone -q --depth 1 --branch "$3" "$2" "$dir/src"
            SRC=$2; SUM="git $(git -C "$dir/src" rev-parse HEAD)"; VER="git-$(git -C "$dir/src" rev-parse --short HEAD)"
            case "$3" in *[0-9]*.*) VER=$(echo "$3" | sed 's/^[^0-9]*//');; esac;;      # a release tag: its version
    files)  tail -n +2 "$recipe/source" | while read -r f to; do   # where it is, where it goes
                [ -n "$f" ] && { curl -fsSL --create-dirs -o "$dir/src/${to:-$f}" "$2/$f" || echo "MISSING: $f"; }; done
            SRC="$2 (the files listed in its source file)"; VER=$(date +%Y%m%d)
            SUM="sha256 $(cd "$dir/src" && find . -type f | sort | xargs cat | sha256sum | cut -d' ' -f1) (all files)";;
    local)  SRC="golem repo: scratch/$2"; VER="git-$(git -c safe.directory='*' -C "$HERE" rev-parse --short HEAD 2>/dev/null || echo local)";;
    alpine) VER=$(apkver "$2"); SRC="Alpine package $2";;
    *)      curl -fsSL -o "$dir/archive" "$1"
            sum=$(sha256sum "$dir/archive" | cut -d' ' -f1); SRC=$1; SUM="sha256 $sum"
            VER=$(basename "$1" | sed -E 's/\.tar\..*$//; s/^[^0-9]*-v?([0-9])/\1/')
            if [ "$2" = unpinned ]; then echo "PIN: $name $sum"
            elif [ "$2" != "$sum" ]; then echo "$name: checksum doesn't match: refusing it"; exit 1; fi
            tar -xf "$dir/archive" -C "$dir/src" --strip-components=1; rm -f "$dir/archive";;
    esac
}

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

apkver() { awk -v p="$1" '/^P:/ { n = substr($0, 3) } /^V:/ && n == p { sub(/-r[0-9]+$/, "", $0); print substr($0, 3); exit }' /lib/apk/db/installed; }
about() { sed -n "s/^$2: //p" "$HERE/pieces/$1/about"; }          # one line of a piece's about file
folder_of() { cat "$STATE"/folders-* 2>/dev/null | awk -v n="$1" '$1 == n { print $2 }'; }
built_with() {                  # Alpine package names -> name-version, as the borrowed compiler had them
    for p in $(about "$1" built-with); do
        v=$(apkver "$p"); printf '%s ' "$p${v:+-$v}"
    done
}

# 1. Build each piece into its own folder.
OFF=$OUT/off-iso; mkdir -p "$OFF"
on_iso() { [ "$(about "$1" on-iso)" != no ]; }
home_of() { if on_iso "$1"; then echo "$PIECES"; else echo "$OFF"; fi; }   # where a piece's folder is made
case "$MODE" in all) BUILD=$ORDER;; build) BUILD=$*;; assemble) BUILD=;; *) echo "make.sh: all, build NAME …, or assemble"; exit 1;; esac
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
[ "$MODE" = build ] && exit 0                  # the rest waits for every piece (make.sh assemble)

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
# What's on the system and where it comes from: /etc/mask/pieces.conf (part of glue, so it's on the map too).
G=$PIECES/$(folder_of glue); mkdir -p "$G/etc/mask"
{ echo "# pieces.conf: name  version  folder  built-on  source"
  for name in $ORDER; do on_iso "$name" || continue; f=$(folder_of "$name"); echo "$name ${f#"$name"-} $f github $(sed -n 's/^source: //p' "$PIECES/$f/piece" | cut -d' ' -f1)"; done
} > "$G/etc/mask/pieces.conf"
# The seed: the borrowed compiler that built every piece. Not on this system, but on the map.
SEED=$PIECES/seed-alpine-$(cat /etc/alpine-release); mkdir -p "$SEED"
{ echo "name: seed"; echo "version: alpine-$(cat /etc/alpine-release)"
  echo "what: the borrowed compiler that built every piece (it isn't on this system)"
  echo "source: Docker image alpine (on GitHub)"; echo "fingerprint: -"
  echo "built-with: $(for p in gcc musl binutils make; do printf '%s-%s ' "$p" "$(apkver "$p")"; done)"; echo "needs:"
} > "$SEED/piece"

# Doors: a piece "rooms" with a door for every program that lives in a room: /rooms/curl -> Mask, which
# runs curl in its room. /rooms comes first in PATH, so typing curl means curl in its room.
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

# 3. Link every piece's files into place: /bin/curl -> /pieces/curl-8.17.0/bin/curl. Two pieces can't own one path.
for d in "$PIECES"/*/; do
    f=$(basename "$d")
    (cd "$d" && find . ! -type d ! -path ./piece) | sed 's|^\./||' | while read -r rel; do
        [ -e "$ROOT/$rel" ] || [ -L "$ROOT/$rel" ] && { echo "two pieces want /$rel (one is $f)"; exit 1; }
        mkdir -p "$(dirname "$ROOT/$rel")"; ln -s "/pieces/$f/$rel" "$ROOT/$rel"
    done
done
mkdir -p "$ROOT/dev" "$ROOT/proc" "$ROOT/sys" "$ROOT/run" "$ROOT/tmp" "$ROOT/root"   # made while running: empty here

# 4. Each piece's own data folder, and the one shared folder (the list is in rooms.conf).
for name in $ORDER; do if on_iso "$name"; then mkdir -p "$ROOT/data/$name"; fi; done
for f in $(sed -n 's/^folders = //p' "$PIECES/$(folder_of mask)/etc/mask/rooms.conf"); do mkdir -p "$ROOT/shared/$f"; done

# 5. Check the map with Mask itself: no strays, and every link points to a piece that's here.
MASK="$PIECES/$(folder_of mask)/bin/mask"
printf 'from = %s\n' "$ROOT" > "$WORK/mask.conf"
MASK_CONF=$WORK/mask.conf "$MASK" strays         # stops the build if a file belongs to no piece
MASK_CONF=$WORK/mask.conf "$MASK" map            # stops the build if a link is MISSING

# 6. Each piece on its own, for  mask get NAME : NAME-VERSION.tar.gz, and their fingerprints (pieces.sums).
mkdir -p "$OUT/pieces"
for d in "$PIECES"/*/ "$OFF"/*/; do f=$(basename "$d"); tar -czf "$OUT/pieces/$f.tar.gz" -C "${d%/*/}" "$f"; done
(cd "$OUT/pieces" && sha256sum *.tar.gz > pieces.sums)

# The recipes too, so  mask get NAME --here  can build a piece on the laptop (tests read them from the pieces disk).
tar -czf "$OUT/pieces/recipes.tar.gz" -C "$HERE" pieces parts

# The start-up image. The processor's microcode goes first, uncompressed, where the kernel looks for it early.
mkdir -p "$WORK/early/kernel/x86/microcode"
cat "$ROOT"/lib/firmware/intel-ucode/* > "$WORK/early/kernel/x86/microcode/GenuineIntel.bin" 2>/dev/null || true
(cd "$WORK/early" && find . | cpio -o -H newc 2>/dev/null) > "$OUT/boot/initramfs.gz"
(cd "$ROOT" && find . | cpio -o -H newc 2>/dev/null | gzip -9) >> "$OUT/boot/initramfs.gz"
ls -lh "$OUT/boot"
