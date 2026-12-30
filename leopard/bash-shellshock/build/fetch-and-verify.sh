#!/bin/sh
# fetch-and-verify.sh [DIR]: download GNU bash 3.2 and the official patches bash32-001..057 from
# ftp.gnu.org into DIR (default: ./sources), check every GPG signature against the GNU keyring
# (signer: Chet Ramey, key BB5869F064EA74AB) and the SHA-256 sums pinned in this repo, and check
# Apple's bash-76.2 diffs in ../apple-bash-76.2 against Apple's GitHub copy and the pinned sums.
# Needs curl, gpgv and sha256sum (any Linux or a modern Mac). Copy DIR to the Leopard Mac afterwards.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
D=${1:-sources}; mkdir -p "$D"; cd "$D"
GNU=https://ftp.gnu.org/gnu
curl -fsS -O $GNU/gnu-keyring.gpg
curl -fsS -O $GNU/bash/bash-3.2.tar.gz -O $GNU/bash/bash-3.2.tar.gz.sig
for i in $(seq -w 1 57); do
  curl -fsS -O $GNU/bash/bash-3.2-patches/bash32-0$i -O $GNU/bash/bash-3.2-patches/bash32-0$i.sig
done
n=0
for f in bash-3.2.tar.gz bash32-0??; do
  gpgv --keyring ./gnu-keyring.gpg "$f.sig" "$f" 2>/dev/null || { echo "BAD SIGNATURE: $f"; exit 1; }
  n=$((n+1))
done
echo "good GPG signatures: $n (tarball + 57 patches)"
sha256sum -c "$HERE/SHA256SUMS.gnu" --quiet && echo "GNU inputs match SHA256SUMS.gnu"
APPLE=https://raw.githubusercontent.com/apple-oss-distributions/bash/bash-76.2
for p in doc_Makefile.in.diff shell.c.diff execute_cmd.c.diff jobs.c.diff text.c.diff setid.diff shell-_BASH_IMPLICIT_DASH_PEE.c.diff display.c.diff; do
  curl -fsS -o apple-$p $APPLE/patches/$p
  cmp -s apple-$p "$HERE/../apple-bash-76.2/$p" || { echo "Apple's $p differs from the copy in this repo"; exit 1; }
done
(cd "$HERE/../apple-bash-76.2" && sha256sum -c "$HERE/SHA256SUMS.apple" --quiet) && echo "Apple diffs match Apple's bash-76.2 and SHA256SUMS.apple"
