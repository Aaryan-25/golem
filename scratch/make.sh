#!/bin/sh
# make.sh: build every piece in order (pieces/NAME: source + build), then the start-up image.
# Runs in Alpine Linux (musl), on GitHub. A piece's checksum that isn't pinned yet is printed as  PIN: name sum.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); OUT=$HERE/out; WORK=$HERE/work; export OUT
apk add -q bash build-base openssl-dev openssl-libs-static zlib-static ca-certificates linux-headers bc bison flex perl elfutils-dev openssl-dev xz curl git cpio diffutils findutils tar bzip2
rm -rf "$OUT" "$WORK"; mkdir -p "$OUT/boot" "$OUT/root" "$WORK"

fetch() {                                   # get a piece's source into $WORK/NAME
    name=$1; dir=$WORK/$name; mkdir -p "$dir"
    set -- $(head -1 "$HERE/pieces/$name/source")
    case "$1" in
    git)   git clone -q --depth 1 --branch "$3" "$2" "$dir/src"; echo "$name: $(git -C "$dir/src" rev-parse --short HEAD)";;
    files) mkdir -p "$dir/src"; tail -n +2 "$HERE/pieces/$name/source" | while read -r f to; do   # where it is, where it goes
               [ -n "$f" ] && { curl -fsSL --create-dirs -o "$dir/src/${to:-$f}" "$2/$f" || echo "MISSING: $f"; }; done;;
    *)     curl -fsSL -o "$dir/archive" "$1"
           sum=$(sha256sum "$dir/archive" | cut -d' ' -f1)
           if [ "$2" = unpinned ]; then echo "PIN: $name $sum"
           elif [ "$2" != "$sum" ]; then echo "$name: checksum doesn't match: refusing it"; exit 1; fi
           mkdir -p "$dir/src"; tar -xf "$dir/archive" -C "$dir/src" --strip-components=1;;
    esac
}

for name in firmware busybox curl doas mask carapace linux; do
    echo "== $name"; fetch "$name"
    (cd "$WORK/$name/src" && . "$HERE/pieces/$name/build")
done

cp -a "$HERE/root/." "$OUT/root/"           # init and /etc: ours
(cd "$OUT/root" && find . | cpio -o -H newc 2>/dev/null | gzip -9) > "$OUT/boot/initramfs.gz"
ls -lh "$OUT/boot"
