#!/bin/sh
# shellshock-check.sh [SHELL...]: the six standard harmless Shellshock checks (default: /bin/bash /bin/sh).
# Prints one line per shell and exits 0 only if every check passes for every shell.
# Nothing here changes the system; checks run in a temporary directory that is removed afterwards.
#
#   CVE-2014-6271  env x='() { :;}; echo VULN' SHELL -c :        prints VULN when vulnerable
#   CVE-2014-7169  env X='() { (a)=>\' SHELL -c "echo date"       writes a file named "echo" when vulnerable
#   CVE-2014-7186  14 here-documents on one command               crashes (signal) when vulnerable
#   CVE-2014-7187  200 nested for loops                           crashes (signal) when vulnerable
#   CVE-2014-6278  env x='() { _; } >_[$($())] { echo VULN; }'    prints VULN when vulnerable
#   CVE-2014-6277  env -i X=' () { }' SHELL -c :                  crashes (signal) when vulnerable
# A stock 10.5 shell fails the first three. The other three do not trigger visibly on 3.2.17,
# but 3.2.57 carries their fixes (patches 055-057) all the same.
[ $# -gt 0 ] || set -- /bin/bash /bin/sh
ORIG=$(pwd)
count() { if command -v jot >/dev/null 2>&1; then jot "$1"; else seq "$1"; fi; }
T=$(mktemp -d /tmp/shellshock-check.XXXXXX) || exit 2
cd "$T" || exit 2
status=0
for b in "$@"; do
  # Resolve to an absolute path (we are in a temporary directory now) and refuse a shell that is
  # missing or does not run: it would otherwise look like one that passes.
  case "$b" in /*) ;; *) b="$ORIG/$b";; esac
  if [ ! -f "$b" ] || [ ! -x "$b" ] || [ "$("$b" -c 'echo alive' 2>/dev/null)" != alive ]; then
    echo "FAIL $b: not a runnable shell"; status=2; continue
  fi
  r=""; bad=0
  out=$(env x='() { :;}; echo VULN' "$b" -c 'echo ok' 2>/dev/null)
  case "$out" in *VULN*) r="$r CVE-2014-6271:VULNERABLE"; bad=1;; *) r="$r CVE-2014-6271:ok";; esac
  rm -f echo; env X='() { (a)=>\' "$b" -c "echo date" >/dev/null 2>&1
  if [ -f echo ]; then r="$r CVE-2014-7169:VULNERABLE"; bad=1; rm -f echo; else r="$r CVE-2014-7169:ok"; fi
  ( "$b" -c 'true <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF' >/dev/null 2>&1; exit $? ) 2>/dev/null; c=$?
  if [ $c -ge 128 ]; then r="$r CVE-2014-7186:VULNERABLE(signal $((c-128)))"; bad=1; else r="$r CVE-2014-7186:ok"; fi
  ( ( for x in $(count 200); do echo "for x$x in ; do :"; done; for x in $(count 200); do echo done; done ) | "$b" >/dev/null 2>&1; exit $? ) 2>/dev/null; c=$?
  if [ $c -ge 128 ]; then r="$r CVE-2014-7187:VULNERABLE(signal $((c-128)))"; bad=1; else r="$r CVE-2014-7187:ok"; fi
  out=$(env x='() { _; } >_[$($())] { echo VULN; }' "$b" -c : 2>/dev/null)
  case "$out" in *VULN*) r="$r CVE-2014-6278:VULNERABLE"; bad=1;; *) r="$r CVE-2014-6278:ok";; esac
  ( env -i X=' () { }' "$b" -c : >/dev/null 2>&1; exit $? ) 2>/dev/null; c=$?
  if [ $c -ge 128 ]; then r="$r CVE-2014-6277:VULNERABLE(signal $((c-128)))"; bad=1; else r="$r CVE-2014-6277:ok"; fi
  if [ $bad = 0 ]; then echo "PASS $b:$r"; else echo "FAIL $b:$r"; [ $status = 0 ] && status=1; fi
done
cd /; rm -rf "$T"
exit $status
