# LeopardBashFix 3.2.57-1: Bash 3.2.57 (Shellshock fix) for Mac OS X 10.5 PowerPC

Replaces `/bin/bash` and `/bin/sh` on Mac OS X 10.5 (PowerPC) with GNU bash 3.2.57:
- GNU bash 3.2 plus all 57 official patches, with Apple's 10.5.8 bash changes (Apple project
  `bash-76.2`);
- built with Apple's flags, with `/bin/sh` as the POSIX-default build.

It fixes CVE-2014-6271, CVE-2014-7169, CVE-2014-7186, CVE-2014-7187, CVE-2014-6277 and
CVE-2014-6278. The installer backs up the current shells first, and an uninstaller restores them
byte for byte. An optional component, off by default, adds network and AFP guest-access
hardening. See `leopard/bash-shellshock/README.md` for everything else.

**PowerPC only.** The installer refuses Intel Macs, and the binaries were not built for Intel.

## Assets

| File | SHA-256 | What |
|---|---|---|
| `LeopardBashFix-3.2.57-1.pkg` | `03cd016f47026a749b39b172e709ced5ec0842e627209968b7d32fd5d75cf304` | the installer (10.5 flat package) |
| `LeopardBashFix-3.2.57-1.dmg` | `59b381b8e7a15147519160f606eecb307e8729d99faeebca33ef26320f7bd2ee` | disk image: the same package, README.md, shellshock-check.sh |
| `bash-3.2.57-leopard-src.tar.gz` | `a4554e62ef8b465b8d929a8b5c4d01755ddddd97c9d5c66c6f1f1ff16f30f94d` | complete corresponding source: the patched tree the binaries were built from (GPL) |
| `SHA256SUMS` | — | the three lines above |

Binaries inside the package (SHA-1, as checked by the installer's scripts):
- `/bin/bash`: `cbb7f697da1689072a8c08132c9afa6e013030c2`
- `/bin/sh`: `d9018b26d086bf88d126f64fa6b206be2308e551`

The source tarball is identical (`diff -r`, no differences) to a tree patched independently on
another machine from the verified upstream files with `build/fetch-and-verify.sh` and the
`apple-bash-76.2/` diffs.

## Check the download

```
shasum -a 256 LeopardBashFix-3.2.57-1.pkg     # on a newer Mac or Linux: sha256sum
```
Leopard's `openssl` has no SHA-256. On the G5, compare SHA-1s instead:

| File | SHA-1 |
|---|---|
| pkg | `107aa23fb422049533100b8e921d0df5d5407c60` |
| dmg | `793a60ae30bd0b141f343506dfcb5fe5ef967fa8` |
| source | `9ad94293fcdbefdf5fceaa78dd381d4b3633ceba` |

## Tested on

Power Mac G5 (PowerMac7,2), Mac OS X 10.5.8 (9L31a), Security Update 2011-004, 2026-12-30.
No restart at any point.

1. **Build:** `build/fetch-and-verify.sh` (58 good GPG signatures, all pinned SHA-256 sums
   match), then `build/build-on-leopard.sh`, then `pkg/make-pkg.sh`.
   - The binaries' machine code and data (`otool -t`, `otool -d`) are identical to a build made
     earlier the same day.
   - That earlier build passed the whole test battery. The one difference is the symbol and
     debug tables.
2. **Shells:** `tests/test-shells.sh`.
   - All six Shellshock checks pass. The stock 3.2.17 fails 6271, 7169 and 7186.
   - `set -o` is identical to Apple's 3.2.17; `shopt` differs only by the new `compat31`.
   - `sh` keeps POSIX mode and `xpg_echo` in Unix2003 and legacy mode.
   - All 140 system scripts parse identically, and the login PATH and `path_helper` are
     identical.
   - bash's own test suite has only differences that Apple's binaries also show.
3. **Package**, on the G5 (`installer -pkg ... -target /`):

   | Step | Result |
   |---|---|
   | install over the shells built earlier that day | backup made, swapped, checks pass, receipt written |
   | install again | "upgrade", **no new backup**, existing backup untouched (same SHA-1 and time) |
   | uninstall | the previous shells back exactly (SHA-1 and dates) |
   | back to Apple's 10.5.8 shells, then install | backup of Apple's originals made, checks pass |
   | install again | no new backup, both backups untouched |
   | uninstall | **Apple's originals back byte for byte** (`3d3bab83466640daebdd3ece5e494daf71a5ca6f`, `46c8bcd74d05080b420c870de5eb644a7030ab1d`, Jun 17 2009, `3.2.17`); the checks then FAIL for 6271, 7169 and 7186, as they should |
   | reinstall | patched again; a new backup folder; the earlier ones untouched |
   | optional hardening selected (`-applyChoiceChangesXML`), on a Mac that already had the settings | backups made; no duplicate lines (`/etc/sysctl.conf` SHA-1 unchanged); values set; AFP guest access off |
   | undo the hardening | `/etc/sysctl.conf` and `com.apple.AppleFileServer.plist` back to their exact earlier SHA-1s; receipt forgotten |

   The installer's choices (`installer -showChoicesXML`): the bash fix is selected and cannot be
   deselected; the hardening is unselected.
4. **Defects found during testing and fixed before this release.** Both failed safely, leaving
   the system unchanged:
   - The first `uninstall.tcsh` did not parse (nested quotes inside backquotes).
   - The second hit a tcsh quirk: a one-line `if` expands an unset variable.

   Both tcsh scripts were then tested in a sandbox copy, with the test variable unset and set,
   and with a corrupted backup and a missing log (both refused).
5. **Sandbox only, not on a real Mac:** the uninstaller's and hardening undo's file handling were
   exercised against copies in `/tmp` (evidence above).
   - On the G5, the hardening was only installed where the settings already existed.
   - The first-time append, and removing a `sysctl.conf` that did not exist before, were tested in
     the sandbox only.

## Not tested

- Intel Macs: not supported, and the installer refuses them.
- 10.5 releases other than 10.5.8.
- PowerPC Macs other than the G5. The binaries are generic `ppc` and should run on any Mac that runs 10.5 (G4 or G5).
- The Installer GUI. All tests used the command-line `installer`, which uses the same Distribution
  and choices.

## Credits

GNU bash by Chet Ramey and the bash contributors; Shellshock fixes in the official bash32-052 to
057 patches. Apple's bash-76.2 changes are from apple-oss-distributions. Packaging, build scripts
and tests by Scott (Elyan Labs), with Claude.
