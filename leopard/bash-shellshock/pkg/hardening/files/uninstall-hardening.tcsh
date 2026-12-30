#!/bin/tcsh -f
# Undo LeopardBashFix's optional hardening: restore /etc/sysctl.conf, the live sysctl values and the
# AFP preferences from the most recent hardening backup.
# Run: sudo /bin/tcsh -f "/Library/Application Support/LeopardBashFix/uninstall-hardening.tcsh"
# (LBF_TEST_ROOT=/some/dir restores files under that dir and leaves live settings alone.)
set R = ""
if ($?LBF_TEST_ROOT) then
  set R = "$LBF_TEST_ROOT"
endif
set D = "$R/Library/Application Support/LeopardBashFix"
if ("$R" == "" && `id -u` != 0) then
  echo 'run as root: sudo /bin/tcsh -f "/Library/Application Support/LeopardBashFix/uninstall-hardening.tcsh"'
  exit 1
endif
if (! -f "$D/hardening-backups.log") then
  echo "no hardening backup recorded: nothing to undo"
  exit 1
endif
cd "$D" || exit 1
set H = "`tail -1 hardening-backups.log`"
set H = "$R$H"
if (! -d "$H") then
  echo "backup $H is missing: refusing"
  exit 1
endif
cd "$H" || exit 1
if (-f sysctl.conf.absent) then
  /bin/rm -f "$R/etc/sysctl.conf" && echo "removed /etc/sysctl.conf (there was none before)"
else if (-f sysctl.conf) then
  /bin/cp -p sysctl.conf "$R/etc/sysctl.conf" && echo "restored /etc/sysctl.conf"
endif
if ("$R" == "") then
  foreach kv (`cat sysctl-live-before.txt`)
    /usr/sbin/sysctl -w "$kv"
  end
else
  echo "(test root: live sysctl values left alone; they would be set to: `cat sysctl-live-before.txt`)"
endif
if (-f com.apple.AppleFileServer.plist) then
  /bin/cp -p com.apple.AppleFileServer.plist "$R/Library/Preferences/com.apple.AppleFileServer.plist" || exit 1
  echo "restored com.apple.AppleFileServer.plist"
  if ("$R" == "") then
    echo "AFP guestAccess = `defaults read /Library/Preferences/com.apple.AppleFileServer guestAccess`"
    set sessions = `netstat -an | grep -c '\.548 .*ESTABLISHED'`
    if ("$sessions" == "0") /bin/launchctl stop com.apple.AppleFileServer
  endif
endif
if ("$R" == "") /usr/sbin/pkgutil --forget com.elyanlabs.leopard.hardening >& /dev/null
set now = "`date '+%Y-%m-%d %H:%M:%S'`"
echo "$now hardening undone from $H" >> "$D/install.log"
echo "hardening undone (backup kept in $H)"
exit 0
