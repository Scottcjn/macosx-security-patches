# LeopardBashFix: Bash 3.2.57 (Shellshock fix) for Mac OS X 10.5 Leopard (PowerPC)

Mac OS X 10.5 ships GNU bash 3.2.17 as both `/bin/bash` and `/bin/sh`. That version is vulnerable to
Shellshock, and Apple's 2014 "OS X bash Update" was only for 10.7–10.9, so no fix exists for 10.5.

This installer replaces both shells with **GNU bash 3.2.57**:
- GNU bash 3.2 plus all 57 official 3.2 patches from ftp.gnu.org;
- **Apple's own changes from its 10.5.8 bash** (Apple open-source project `bash-76.2`);
- built with Apple's compiler flags, so the shells behave as before. `/bin/sh` keeps its POSIX
  mode and `xpg_echo` default, and the Unix2003/legacy switch still works.

The current shells are backed up first, and an uninstaller puts them back byte for byte.

## What it fixes

| CVE | NVD | Fixed by | Bug (NVD summary) | Detected on stock 10.5 by the harmless check |
|---|---|---|---|---|
| CVE-2014-6271 | [NVD](https://nvd.nist.gov/vuln/detail/CVE-2014-6271) (9.8) | bash32-052 | trailing commands after a function definition in an environment variable are executed ("Shellshock") | yes |
| CVE-2014-7169 | [NVD](https://nvd.nist.gov/vuln/detail/CVE-2014-7169) (9.8) | bash32-053 | incomplete fix for 6271: malformed function definitions still let an environment variable write files or run code | yes |
| CVE-2014-7186 | [NVD](https://nvd.nist.gov/vuln/detail/CVE-2014-7186) (10.0) | bash32-055 | out-of-bounds access in the redirection code (many here-documents) | yes (the stock shell crashes) |
| CVE-2014-7187 | [NVD](https://nvd.nist.gov/vuln/detail/CVE-2014-7187) (10.0) | bash32-055 | off-by-one in `read_token_word` (deeply nested loops) | no visible effect on 3.2.17 |
| CVE-2014-6277 | [NVD](https://nvd.nist.gov/vuln/detail/CVE-2014-6277) (10.0) | bash32-056 | uninitialized here-document delimiter when parsing imported functions | no visible effect on 3.2.17 |
| CVE-2014-6278 | [NVD](https://nvd.nist.gov/vuln/detail/CVE-2014-6278) (8.8) | bash32-057 | nested command substitution in an imported function runs trailing code | no visible effect on 3.2.17 |

Scores are NVD base scores. Patch **bash32-054** also changes how bash exports functions: only
variables named `BASH_FUNC_name%%` are imported as functions. That closes the whole class of
"function definition in an arbitrary environment variable" attacks, the same change every vendor
shipped in 2014. Scripts that pass functions to child shells with `export -f` keep working.

Patches 018–051 are the other official bug fixes of bash 3.2 since 10.5.8's 3.2.17 (001–017).

## What it does not fix

- **Other programs.** It does not fix anything except bash: OpenSSL 0.9.7l, OpenSSH 5.2p1, curl
  7.16.4, Apache and the rest of Leopard stay as they are.
- **Copies of bash elsewhere.** It does not replace other copies of bash (MacPorts, Tigerbrew,
  `/usr/local/bin/bash`, or copies inside applications).
- **Intel Macs.** It does not support them: the binaries are **PowerPC only**, and the installer
  refuses Intel Macs. A single-pass universal build would compile the i386 slice with PowerPC's
  byte-order settings (`WORDS_BIGENDIAN` in bash's `config.h`), and we have no Intel 10.5 machine
  to test a fixed one on. `/bin/sh` is needed to boot, so an untested one is not shipped.
- **Shells you have not restarted.** Shells already running keep the old binary until they exit;
  new ones get the new one. No restart is needed.

## Install

1. Download `LeopardBashFix-3.2.57-1.dmg` (or the `.pkg`) from the release page. Check its
   SHA-256 against `RELEASE_NOTES.md`.
2. Open the package and follow Installer. **Customize** shows the optional hardening component
   (off by default, see below).

   From Terminal:
   ```
   sudo installer -pkg LeopardBashFix-3.2.57-1.pkg -target /
   ```
3. What the installer does:
   - **preinstall:** refuses unless the Mac runs Darwin 9 (`uname -r` 9.x, which editing
     `SystemVersion.plist` cannot fake) with a 10.5 build number (9xxx), on PowerPC, installing
     onto the running system. It then copies the current `/bin/bash` and `/bin/sh`, with `ls -le`
     and SHA-1 checksums, to `/Library/Application Support/LeopardBashFix/backup-<date>-<time>/`.
     A new folder is made every time and never overwritten. If the shells already are this
     version, no backup is made.
   - **payload:** stages the new binaries in `/Library/Application Support/LeopardBashFix/3.2.57/`;
     Installer never writes `/bin` itself.
   - **postinstall:**
     1. checks the staged binaries' SHA-1, that they run, and that `sh` is the POSIX build;
     2. runs the six Shellshock checks on them;
     3. swaps them into `/bin` with `install` + `mv` (an atomic rename; running shells keep the
        old file), keeping owners and modes (`/bin/bash` 0755, `/bin/sh` 0555, root:wheel);
     4. runs the checks again and logs them to `install.log` and the system log;
     5. writes `RECEIPT.txt`.

     If the installed shells fail a check, it puts this run's backup back and reports failure.

## Verify

```
sh "/Library/Application Support/LeopardBashFix/shellshock-check.sh"
```
It prints `PASS /bin/bash: CVE-2014-6271:ok ...` for each shell and exits 0 when all six checks
pass. The checks are the standard harmless ones (they print a word, create a file named `echo` in
a temporary folder, or count crashes). You can also run it before installing: on a stock 10.5 it
reports `FAIL` for 6271, 7169 and 7186.

`/bin/bash --version` shows `3.2.57(1)-release`.

## Uninstall

```
sudo /bin/tcsh -f "/Library/Application Support/LeopardBashFix/uninstall.tcsh"
```
- It restores `/bin/bash` and `/bin/sh` from the most recent backup, then checks the result against
  that backup's recorded SHA-1s.
- It shows the Shellshock checks: Apple's original shells fail them, as expected.
- It removes the staged binaries and forgets the receipt. Backups and logs stay.
- It uses only `tcsh`, `cp` and `mv`, so it works even if both shells were broken.

## Optional hardening (off by default)

Select **Network and file-sharing hardening** under Customize. From Terminal, use
`installer -showChoicesXML`, set `hardening` selected and pass the file with
`-applyChoiceChangesXML`. What it does:
- **`/etc/sysctl.conf`:** appends `net.inet.icmp.drop_redirect=1` (ignore ICMP redirects; on by
  default in OS X until CVE-2015-1103), `net.inet6.icmp6.rediraccept=0` and
  `net.inet.icmp.bmcastecho=0` (no echo replies to broadcast or multicast). Lines already present
  are not added again. The file and the current values are backed up first. Leopard's `launchctl`
  applies the file at every boot, and the installer also sets the values immediately.
- **AFP file sharing:** turns off guest access (`guestAccess = false`); File Sharing itself stays as
  it is. `com.apple.AppleFileServer.plist` is backed up first.

Undo: `sudo /bin/tcsh -f "/Library/Application Support/LeopardBashFix/uninstall-hardening.tcsh"`.

## Build it yourself

Fetch and verify on any machine with `curl`, `gpgv` and `sha256sum`:
```
sh build/fetch-and-verify.sh sources
```
This checks all 58 GPG signatures (Chet Ramey, key `BB5869F064EA74AB`, from the GNU keyring), the
pinned SHA-256 sums in `build/SHA256SUMS.gnu`, and Apple's diffs against Apple's GitHub copy and
`build/SHA256SUMS.apple`.

Build on Mac OS X 10.5 PowerPC (Xcode 3.1.4):
```
sh build/build-on-leopard.sh sources build/out
sh tests/test-shells.sh /bin/bash /bin/sh build/out/bash build/out/sh
sudo sh pkg/make-pkg.sh build/out/bash build/out/sh build/dist 1
```
- `build-on-leopard.sh` re-checks the inputs against `build/SHA1SUMS` (Leopard's openssl has no
  SHA-256) and patches a clean tree.
- It configures with Apple's flags from `apple-bash-76.2/Makefile`:
  `CFLAGS="-Os -g -pipe -no-cpp-precomp -mdynamic-no-pic -DM_UNIX"`,
  `-Wl,-search_paths_first`, `--prefix=/usr --bindir=/bin --mandir=/usr/share --enable-debugger`.
  For `sh` it adds `--enable-strict-posix-default`.
- It builds with a serial `make` (bash 3.2 races under `-j`).
- It writes the patched source tree as `bash-3.2.57-leopard-src.tar.gz`.

### Apple's changes (apple-bash-76.2/)

These are copied unchanged from https://github.com/apple-oss-distributions/bash/tree/bash-76.2, the
bash that Apple's Mac OS X 10.5.8 release lists. Apple's copy of `bash-3.2.tar.gz` there is
byte-identical to GNU's, and Apple's `bash32-001`–`017` are identical to GNU's.

| Diff | What it does | Applied |
|---|---|---|
| `shell.c.diff` | Unix2003 `COMPAT_MODE("bin/sh")`: in legacy mode `/bin/sh` runs `/bin/bash`; Tiger-compatible setuid handling | yes |
| `setid.diff` | setuid/setreuid in privileged mode | yes |
| `shell-_BASH_IMPLICIT_DASH_PEE.c.diff` | `_BASH_IMPLICIT_DASH_PEE` turns on `-p` for `sh` | yes |
| `execute_cmd.c.diff` | treat `EBADEXEC` like `ENOEXEC` when running a file | yes |
| `text.c.diff`, `display.c.diff` | readline: beep at end of line; allocation order | yes |
| `doc_Makefile.in.diff` | install `bash.info` from the build directory | yes |
| `jobs.c.diff` | `compact_jobs_list` return value | **no**: superseded by the official bash32-018, which fixes the same function more completely |
| `Makefile` | Apple's build recipe (flags above) | reference |

**Licenses.** GNU bash and its official patches are GPL version 2 or later. Apple's diffs modify
GNU bash and are distributed under the same GPL. They are Apple's open-source releases of GPL
code, not APSL code. The complete corresponding source of the binaries is the release asset
`bash-3.2.57-leopard-src.tar.gz`, and the scripts here reproduce it from the verified upstream
files. The installer scripts, checks and build scripts are under this repository's Apache License
2.0.

## Tested on

- **Machine:** Power Mac G5 (PowerMac7,2, dual 2.0 GHz PowerPC 970), Mac OS X 10.5.8 (build
  9L31a, Security Update 2011-004), Xcode 3.1.4, Apple gcc 4.0.1 (build 5493).
- **Shellshock checks:** all six pass for the new `/bin/bash` and `/bin/sh`, including indirectly
  through Perl `system()`, Python `os.system()` and login shells. The stock shells fail 6271, 7169
  and 7186.
- **Behaviour versus Apple's 3.2.17:** `set -o` is identical; `shopt` is identical except for the
  new `compat31` option (off). `sh` keeps POSIX mode and `xpg_echo` in both Unix2003 and legacy
  mode. All 140 system shell scripts on 10.5.8 (`/etc/rc*`, `/etc/periodic`, `/usr/libexec`,
  `/usr/bin`, `/usr/sbin`, `/etc/profile`, `/etc/bashrc`) parse identically, and the login-shell
  `PATH` and `path_helper` output are identical.
- **bash's own test suite (3.2.57's):** every remaining difference also occurs, identically, with
  Apple's 3.2.17. The new bash has fewer (9 versus 29 lines, all from tests that need `/dev/tty`);
  `sh` shows 392 versus 419, from POSIX mode.
- **System after install:** new ssh logins (sshd's wrapper is a `/bin/sh` script), `sudo`, and
  `periodic daily` all work, and the system log is clean.
- **Package:** install over an already-patched system (no new backup), install again (backups
  untouched), uninstall (Apple's originals back byte for byte, the checks fail as expected),
  reinstall. Details are in `RELEASE_NOTES.md`.

## Files installed

```
/bin/bash, /bin/sh                                   (replaced; originals backed up)
/Library/Application Support/LeopardBashFix/
    3.2.57/bash, 3.2.57/sh                           staged copies
    backup-<date>-<time>/{bash,sh,ls-before.txt,sha1-before.txt}
    backups.log, install.log, RECEIPT.txt
    shellshock-check.sh, uninstall.tcsh, README.md
    uninstall-hardening.tcsh, hardening-backup-*/    (only with the optional component)
```
Receipts: `com.elyanlabs.leopard.bashfix` and `com.elyanlabs.leopard.hardening` (`pkgutil --pkgs`).
