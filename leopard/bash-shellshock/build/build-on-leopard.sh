#!/bin/sh
# build-on-leopard.sh SOURCES OUT: build /bin/bash and /bin/sh replacements on Mac OS X 10.5 PowerPC
# with Xcode 3.1.4's Apple gcc 4.0.1, the way Apple built 10.5.8's bash (project bash-76.2):
#   GNU bash 3.2 + official patches 001-057 + Apple's diffs (all but jobs.c.diff, which bash32-018
#   supersedes), Apple's flags; sh = the same source with --enable-strict-posix-default (POSIX mode
#   and xpg_echo by default), as Apple's Makefile does.
# SOURCES holds what fetch-and-verify.sh downloaded and checked. Writes OUT/bash, OUT/sh and the
# complete patched source tree OUT/bash-3.2.57-leopard-src.tar.gz (for GPL distribution).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
S=$(cd "$1" && pwd); mkdir -p "$2"; OUT=$(cd "$2" && pwd)
APPLE="$HERE/../apple-bash-76.2"
case "$(uname -r)" in 9.*) ;; *) echo "build on Mac OS X 10.5 (Darwin 9)"; exit 1;; esac
# Leopard's openssl has no SHA-256: re-check the inputs against the pinned SHA-1 sums.
while read f sum; do
  case "$f" in *.diff) p="$APPLE/$f";; *) p="$S/$f";; esac
  [ "$(openssl sha1 < "$p")" = "$sum" ] || { echo "checksum mismatch: $f"; exit 1; }
done < "$HERE/SHA1SUMS"
echo "inputs match SHA1SUMS"
W=$(mktemp -d /tmp/bash-build.XXXXXX)
prepare() { # $1 = directory: extract and patch a clean tree
  mkdir -p "$1"; tar -C "$1" -xzf "$S/bash-3.2.tar.gz"
  ( cd "$1/bash-3.2"
    for i in $(jot -w %03d 57 1); do patch -s -p0 < "$S/bash32-$i"; done
    for p in doc_Makefile.in.diff shell.c.diff execute_cmd.c.diff text.c.diff setid.diff shell-_BASH_IMPLICIT_DASH_PEE.c.diff display.c.diff; do
      patch -s -lp0 < "$APPLE/$p"
    done
    grep -q '#define PATCHLEVEL 57' patchlevel.h )
}
prepare "$W/src"
( cd "$W/src" && mv bash-3.2 bash-3.2.57-leopard && tar -czf "$OUT/bash-3.2.57-leopard-src.tar.gz" bash-3.2.57-leopard )
for v in bash sh; do
  prepare "$W/$v"
  extra=""; [ $v = sh ] && extra="--enable-strict-posix-default"
  ( cd "$W/$v/bash-3.2"
    env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME="$HOME" \
      CC=/usr/bin/gcc CFLAGS="-arch ppc -Os -g -pipe -no-cpp-precomp -mdynamic-no-pic -DM_UNIX" \
      LDFLAGS="-arch ppc -Wl,-search_paths_first" LDFLAGS_FOR_BUILD="-g" \
      ./configure --prefix=/usr --bindir=/bin --mandir=/usr/share --enable-debugger $extra > ../configure.log 2>&1
    # serial make: bash 3.2's makefiles race on lib/intl/libintl.h under -j
    env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME="$HOME" make > ../make.log 2>&1 )
  cp "$W/$v/bash-3.2/bash" "$OUT/$v"
done
[ "$("$OUT/sh" -c 'set -o' | grep -c 'posix.*on')" = 1 ]
[ "$("$OUT/bash" -c 'set -o' | grep -c 'posix.*on')" = 0 ]
"$OUT/bash" --version | head -1
openssl sha1 "$OUT/bash" "$OUT/sh" "$OUT/bash-3.2.57-leopard-src.tar.gz"
echo "test: sh $HERE/../tests/test-shells.sh /bin/bash /bin/sh $OUT/bash $OUT/sh"
rm -rf "$W"
