#!/bin/sh
# test-shells.sh OLD_BASH OLD_SH NEW_BASH NEW_SH: Shellshock checks and behaviour parity (read-only, temp dir).
OB=$1; OS=$2; NB=$3; NS=$4
for v in OB OS NB NS; do eval "b=\$$v"; case "$b" in /*) ;; *) b="$(pwd)/$b";; esac
  [ -f "$b" ] && [ -x "$b" ] && [ "$("$b" -c 'echo alive' 2>/dev/null)" = alive ] || { echo "not a runnable shell: $b"; exit 2; }
  eval "$v=\$b"; done
count() { if command -v jot >/dev/null 2>&1; then jot "$1"; else seq "$1"; fi; }
T=$(mktemp -d /tmp/shtest.XXXXXX); cd $T
shock() { # $1 = shell
  b=$1; r=""
  out=$(env x='() { :;}; echo VULN' $b -c 'echo ok' 2>/dev/null); case "$out" in *VULN*) r="$r 6271:VULN";; *) r="$r 6271:ok";; esac
  rm -f echo; env X='() { (a)=>\' $b -c "echo date" >/dev/null 2>&1; if [ -f echo ]; then r="$r 7169:VULN"; rm -f echo; else r="$r 7169:ok"; fi
  if $b -c 'true <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF <<EOF' >/dev/null 2>&1; then r="$r 7186:ok"; else c=$?; [ $c -ge 128 ] && r="$r 7186:VULN(sig$c)" || r="$r 7186:ok($c)"; fi
  ( for x in $(count 200); do echo "for x$x in ; do :"; done; for x in $(count 200); do echo done; done ) | $b >/dev/null 2>&1; c=$?; [ $c -ge 128 ] && r="$r 7187:VULN(sig$c)" || r="$r 7187:ok"
  out=$(env x='() { _; } >_[$($())] { echo VULN; }' $b -c : 2>/dev/null); case "$out" in *VULN*) r="$r 6278:VULN";; *) r="$r 6278:ok";; esac
  env -i X=' () { }' $b -c 'echo t' >/dev/null 2>&1; c=$?; [ $c -ge 128 ] && r="$r 6277:VULN(sig$c)" || r="$r 6277:ok"
  out=$(env 'BASH_FUNC_f%%=() { echo imported; }' $b -c 'f' 2>/dev/null); r="$r func-import:${out:-none}"
  echo "$r"
}
for s in "old-bash $OB" "old-sh $OS" "new-bash $NB" "new-sh $NS"; do set -- $s; printf '%-9s %s\n' $1 "$(shock $2)"; done
echo
probe() { # behaviour snapshot
  $1 -c 'echo "v=${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}"; echo "a\tb"; echo -n x; echo; shopt -p | sort | md5; set -o | sort | md5; echo "posix=$(set -o | grep -c "posix.*on")"; printf "%s|" $((7*6)) "$(echo hi | tr a-z A-Z)"; echo; case abc in a*) echo glob;; esac; x=(1 2 3) 2>/dev/null && echo "arr=${#x[@]}"; f() { return 3; }; f; echo "rc=$?"; echo $(( 1<<10 )); echo ${PWD:+set}; trap "echo trap" EXIT' 2>&1 | tr '\n' ' '
}
for s in "old-bash $OB" "new-bash $NB" "old-sh $OS" "new-sh $NS"; do set -- $s; printf '%-9s %s\n' $1 "$(probe $2)"; done
echo "legacy-mode sh (COMMAND_MODE=legacy -> Apple execs /bin/bash):"
for s in "old-sh $OS" "new-sh $NS"; do set -- $s; printf '%-9s %s\n' $1 "$(COMMAND_MODE=legacy $2 -c 'echo "a\tb"; set -o | grep -c "posix.*on"' 2>&1 | tr '\n' ' ')"; done
echo
echo "syntax check (-n) of system /bin/sh scripts with new sh and new bash:"
bad=0; n=0
for f in /etc/rc* /etc/periodic/*/* /usr/libexec/* /usr/sbin/periodic /etc/profile /etc/bashrc /usr/bin/* /usr/sbin/*; do
  [ -f "$f" ] && [ -r "$f" ] || continue
  h=$(head -c 40 "$f" 2>/dev/null | head -1)
  case "$h" in '#!/bin/sh'*|'#! /bin/sh'*|'#!/bin/bash'*|'#! /bin/bash'*) ;; *) case "$f" in /etc/profile|/etc/bashrc) ;; *) continue;; esac;; esac
  n=$((n+1))
  o=$($OS -n "$f" 2>&1); oc=$?; nn=$($NS -n "$f" 2>&1); nc=$?
  ob=$($OB -n "$f" 2>&1); obc=$?; nb=$($NB -n "$f" 2>&1); nbc=$?
  if [ $oc != $nc ] || [ $obc != $nbc ]; then bad=$((bad+1)); echo "  DIFF $f old-sh=$oc new-sh=$nc old-bash=$obc new-bash=$nbc"; fi
done
echo "  $n scripts checked, $bad differ"
echo
echo "login shell and path_helper:"
for s in "old-bash $OB" "new-bash $NB"; do set -- $s; printf '%-9s %s\n' $1 "$(env -i HOME=$HOME USER=$USER TERM=dumb $2 -l -c 'echo "PATH=$PATH"; type cd | head -1' 2>&1 | tr '\n' ' ')"; done
for s in "old-sh $OS" "new-sh $NS"; do set -- $s; printf '%-9s %s\n' $1 "$($2 /usr/libexec/path_helper -s 2>&1 | tr '\n' ' ')"; done
cd /; rm -rf $T
