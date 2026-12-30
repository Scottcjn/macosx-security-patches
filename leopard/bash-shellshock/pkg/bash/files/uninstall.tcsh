#!/bin/tcsh -f
# LeopardBashFix @VERSION@ uninstaller: put back the /bin/bash and /bin/sh this package backed up
# (the most recent backup in backups.log). tcsh, cp and mv only, so it works even if both shells
# are broken. Run: sudo /bin/tcsh -f "/Library/Application Support/LeopardBashFix/uninstall.tcsh"
# (LBF_TEST_ROOT=/some/dir runs it against a copy of /bin and the support folder under that dir.)
set R = ""
if ($?LBF_TEST_ROOT) then
  set R = "$LBF_TEST_ROOT"
endif
set D = "$R/Library/Application Support/LeopardBashFix"
if ("$R" == "" && `id -u` != 0) then
  echo 'run as root: sudo /bin/tcsh -f "/Library/Application Support/LeopardBashFix/uninstall.tcsh"'
  exit 1
endif
if (! -f "$D/backups.log") then
  echo "no backups.log: this package never replaced the shells here, nothing to restore"
  exit 1
endif
cd "$D" || exit 1
set B = "`tail -1 backups.log`"
set B = "$R$B"
if (! -d "$B") then
  echo "backup folder $B is missing: refusing"
  exit 1
endif
cd "$B" || exit 1
if (! -f bash || ! -f sh || ! -f sha1-before.txt) then
  echo "backup $B is incomplete: refusing"
  exit 1
endif
set want_bash = `grep '/bin/bash)' sha1-before.txt | sed 's/.*= //'`
set want_sh = `grep '/bin/sh)' sha1-before.txt | sed 's/.*= //'`
set have_bash = `/usr/bin/openssl sha1 < bash`
set have_sh = `/usr/bin/openssl sha1 < sh`
if ("$have_bash" != "$want_bash" || "$have_sh" != "$want_sh") then
  echo "backup files in $B do not match their recorded checksums: refusing"
  exit 1
endif
/bin/cp -p bash "$R/bin/bash.lbf-rb" || exit 1
/bin/mv -f "$R/bin/bash.lbf-rb" "$R/bin/bash" || exit 1
/bin/cp -p sh "$R/bin/sh.lbf-rb" || exit 1
/bin/mv -f "$R/bin/sh.lbf-rb" "$R/bin/sh" || exit 1
cd "$R/bin" || exit 1
set got_bash = `/usr/bin/openssl sha1 < bash`
set got_sh = `/usr/bin/openssl sha1 < sh`
if ("$got_bash" != "$want_bash" || "$got_sh" != "$want_sh") then
  echo "restore did not produce the backed-up files"
  exit 1
endif
echo "restored /bin/bash ($got_bash) and /bin/sh ($got_sh) from $B"
/bin/ls -le "$R/bin/bash" "$R/bin/sh"
echo "Shellshock checks on the restored shells (a stock 10.5 shell FAILS them, as expected):"
cd "$D" || exit 1
"$R/bin/sh" shellshock-check.sh "$R/bin/bash" "$R/bin/sh"
/bin/rm -rf "$D/@BASH_VERSION@"
if ("$R" == "") /usr/sbin/pkgutil --forget com.elyanlabs.leopard.bashfix >& /dev/null
set now = "`date '+%Y-%m-%d %H:%M:%S'`"
echo "$now uninstalled: restored $B" >> "$D/install.log"
echo "uninstalled. Backups and logs stay in $D."
exit 0
