#!/bin/sh
# make-pkg.sh BASH_BIN SH_BIN OUTDIR [RELEASE]: build the LeopardBashFix flat installer package and
# disk image on Mac OS X 10.5 (run as root, so the payload records root ownership):
#   sudo sh pkg/make-pkg.sh build/out/bash build/out/sh build/dist 1
# BASH_BIN/SH_BIN are the bash and POSIX-default sh built by build/build-on-leopard.sh.
# Produces OUTDIR/LeopardBashFix-<bash version>-<release>.pkg and .dmg (the same pkg plus README and
# checker). Layout is what PackageMaker 3 / pkgbuild write: a product archive with a Distribution and
# two component packages (PackageInfo, Bom, gzip'd odc cpio Payload, Scripts), flattened by pkgutil.
set -eu
[ "$(id -u)" = 0 ] || { echo "run as root (sudo)"; exit 1; }
BASH_BIN=$1; SH_BIN=$2; OUT=$3; REL=${4:-1}
HERE=$(cd "$(dirname "$0")" && pwd)
BV=$("$BASH_BIN" -c 'echo ${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}.${BASH_VERSINFO[2]}')
V="$BV-$REL"
A_SHA1=$(openssl sha1 < "$BASH_BIN"); S_SHA1=$(openssl sha1 < "$SH_BIN")
[ "$("$SH_BIN" -c 'set -o' | grep -c 'posix.*on')" = 1 ] || { echo "$SH_BIN is not the POSIX-default build"; exit 1; }
W=$(mktemp -d /tmp/lbf-pkg.XXXXXX); X=$W/expanded
sub() { sed -e "s|@VERSION@|$V|g; s|@BASH_VERSION@|$BV|g; s|@BASH_SHA1@|$A_SHA1|g; s|@SH_SHA1@|$S_SHA1|g" "$@"; }
libdirs() { # $1 = staging root: /Library and Application Support with the system's owners and modes
  mkdir -p "$1/Library/Application Support/LeopardBashFix"
  chown root:admin "$1/Library" "$1/Library/Application Support" "$1/Library/Application Support/LeopardBashFix"
  chmod 1775 "$1/Library"; chmod 775 "$1/Library/Application Support"; chmod 755 "$1/Library/Application Support/LeopardBashFix"
  chown root:wheel "$1"; chmod 755 "$1"
}
component() { # $1 = name, $2 = staging root, $3 = identifier, $4 = scripts dir
  P="$X/$1.pkg"; mkdir -p "$P/Scripts"
  for s in "$4"/*; do sub "$s" > "$P/Scripts/$(basename "$s")"; done
  chown -R root:wheel "$P/Scripts"; chmod 755 "$P/Scripts"/*
  (cd "$2" && pax -w -x cpio .) | gzip -9 > "$P/Payload"
  mkbom "$2" "$P/Bom"
  kb=$(du -sk "$2" | awk '{print $1}'); n=$(find "$2" | wc -l | tr -d ' ')
  scripts=""; for s in "$P/Scripts"/*; do b=$(basename "$s"); scripts="$scripts        <$b file=\"./$b\"/>
"; done
  printf '<pkg-info format-version="2" identifier="%s" version="%s" install-location="/" auth="root">\n    <payload installKBytes="%s" numberOfFiles="%s"/>\n    <scripts>\n%s    </scripts>\n</pkg-info>\n' "$3" "$V" "$kb" "$n" "$scripts" > "$P/PackageInfo"
  echo "$kb"
}
# Component A: the shells (staged; the scripts back up and swap /bin/bash and /bin/sh).
RA=$W/rootA; libdirs $RA; L="$RA/Library/Application Support/LeopardBashFix"
mkdir -p "$L/$BV"; cp "$BASH_BIN" "$L/$BV/bash"; cp "$SH_BIN" "$L/$BV/sh"
chown root:wheel "$L/$BV" "$L/$BV/bash" "$L/$BV/sh"; chmod 755 "$L/$BV" "$L/$BV/bash"; chmod 555 "$L/$BV/sh"
sub "$HERE/bash/files/shellshock-check.sh" > "$L/shellshock-check.sh"; sub "$HERE/bash/files/uninstall.tcsh" > "$L/uninstall.tcsh"
sub "$HERE/../README.md" > "$L/README.md"
chown root:wheel "$L/shellshock-check.sh" "$L/uninstall.tcsh" "$L/README.md"; chmod 755 "$L/shellshock-check.sh" "$L/uninstall.tcsh"; chmod 644 "$L/README.md"
A_KB=$(component bashfix $RA com.elyanlabs.leopard.bashfix "$HERE/bash/scripts")
# Component B: optional hardening.
RB=$W/rootB; libdirs $RB; L="$RB/Library/Application Support/LeopardBashFix"
sub "$HERE/hardening/files/uninstall-hardening.tcsh" > "$L/uninstall-hardening.tcsh"; chown root:wheel "$L/uninstall-hardening.tcsh"; chmod 755 "$L/uninstall-hardening.tcsh"
B_KB=$(component hardening $RB com.elyanlabs.leopard.hardening "$HERE/hardening/scripts")
# Product.
mkdir -p "$X/Resources/en.lproj"
for f in Welcome.html License.txt; do sub "$HERE/resources/$f" > "$X/Resources/en.lproj/$f"; done
sub "$HERE/Distribution.xml" | sed -e "s|@A_KB@|$A_KB|; s|@B_KB@|$B_KB|" > "$X/Distribution"
mkdir -p "$OUT"; PKG="$OUT/LeopardBashFix-$V.pkg"; rm -f "$PKG"
pkgutil --flatten "$X" "$PKG"
# Disk image: the package, the README and the checker.
DM=$W/dmg; mkdir -p "$DM"; cp "$PKG" "$DM/"; sub "$HERE/../README.md" > "$DM/README.md"; sub "$HERE/bash/files/shellshock-check.sh" > "$DM/shellshock-check.sh"; chmod 755 "$DM/shellshock-check.sh"
DMG="$OUT/LeopardBashFix-$V.dmg"; rm -f "$DMG"
hdiutil create -quiet -volname "LeopardBashFix $V" -srcfolder "$DM" -format UDZO -imagekey zlib-level=9 "$DMG"
if [ -n "${SUDO_USER:-}" ]; then chown "$SUDO_USER" "$PKG" "$DMG"; fi
rm -rf "$W"
echo "bash $BV: /bin/bash sha1 $A_SHA1, /bin/sh sha1 $S_SHA1"
for f in "$PKG" "$DMG"; do ls -l "$f"; openssl sha1 "$f"; done
