# Mac OS X Security Patches (PowerPC & Intel)

[![BCOS Certified](https://img.shields.io/badge/BCOS-Certified-brightgreen?style=flat&logo=data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0id2hpdGUiPjxwYXRoIGQ9Ik0xMiAxTDMgNXY2YzAgNS41NSAzLjg0IDEwLjc0IDkgMTIgNS4xNi0xLjI2IDktNi40NSA5LTEyVjVsLTktNHptLTIgMTZsLTQtNCA1LjQxLTUuNDEgMS40MSAxLjQxTDEwIDE0bDYtNiAxLjQxIDEuNDFMMTAgMTd6Ii8+PC9zdmc+)](BCOS.md)
Security patches for legacy Mac OS X versions that Apple no longer supports.

## New: Shellshock fix for Leopard (PowerPC)

[LeopardBashFix](leopard/bash-shellshock/README.md) replaces Mac OS X 10.5's bash 3.2.17 with GNU bash 3.2.57 (all official patches, Apple's own 10.5.8 changes kept), fixing CVE-2014-6271, -7169, -7186, -7187, -6277 and -6278. Installer, uninstaller and full source; see the [release](https://github.com/Scottcjn/macosx-security-patches/releases/tag/leopard-bashfix-3.2.57-1).

## Corrections (2026-12-30)

We audited the Leopard install on a Power Mac G5 and checked every CVE ID against NVD. Earlier versions of these docs had mistakes. What changed:

- **Four CVE labels were wrong.** Only CVE-2008-1447 (Kaminsky DNS cache poisoning) matches what its patch does. The other four IDs belong to unrelated bugs:
  - [CVE-2009-2414](https://nvd.nist.gov/vuln/detail/CVE-2009-2414) is a libxml2 stack-recursion bug, not TCP sequence numbers.
  - [CVE-2010-0036](https://nvd.nist.gov/vuln/detail/CVE-2010-0036) is a CoreAudio MP4 buffer overflow, not HFS+.
  - [CVE-2011-0182](https://nvd.nist.gov/vuln/detail/CVE-2011-0182) is an Intel-only kernel bug (`i386_set_ldt` call gates), not a font bug. It does not apply to PowerPC.
  - [CVE-2014-4377](https://nvd.nist.gov/vuln/detail/CVE-2014-4377) is a CoreGraphics PDF bug in iOS and Apple TV, not IOKit.

  These four patches are now described by what they do, with no CVE claimed. Directory and file names still carry the old IDs so the build scripts keep working.
- **They are user-space interposers, not kernel fixes.** They only act inside processes that load them through `DYLD_INSERT_LIBRARIES`. On the G5 we audited they were installed but no process had loaded them. See [Activating and checking the interposers](#activating-and-checking-the-interposers).
- **The red-team "proof" shows that the libraries load and change behaviour in a test program.** No exploit was run against them, so it does not show an attack being blocked.
- **"Mac OS X 10.5.9" is not an Apple release.** Apple's last Leopard update is 10.5.8. "10.5.9" was a community label for 10.5.8 (build 9L31a) with these patches installed, not an OS update.
- **The Tiger builds of these five do not hook anything yet.** The sources in `kernel_patches/` and the dylibs in `build/patches/` define helper functions but have no interpose entries, so loading them changes nothing. The working interposers are the Leopard and Snow Leopard versions.

## WARNING - EXPERIMENTAL

**These patches are EXPERIMENTAL and have NOT been tested on all hardware configurations.**

- Use at your own risk
- Make a FULL BACKUP before installing
- Test on non-production machines first
- Some patches may cause kernel panics on certain hardware

## Supported Versions

| OS Version | Codename | Architecture | Status |
|------------|----------|--------------|--------|
| Mac OS X 10.3 | Panther | PowerPC | Planned |
| Mac OS X 10.4 | Tiger | PowerPC | **Active** |
| Mac OS X 10.5 | Leopard | PowerPC/Intel | Planned |
| Mac OS X 10.6 | Snow Leopard | Intel | **Active** |

## CVEs Addressed

### Tiger (10.4) - Currently Implemented

| CVE | Description | Severity | Method |
|-----|-------------|----------|--------|
| CVE-2008-1447 | DNS cache poisoning (Kaminsky) | High | Port randomization (helper code only on Tiger, not hooked) |
| None (was mislabelled CVE-2009-2414) | Extra randomness around TCP `connect()` | — | Helper code only on Tiger, not hooked |
| None (was mislabelled CVE-2010-0036) | Size checks on HFS+ file reads and writes | — | Helper code only on Tiger, not hooked |
| None (was mislabelled CVE-2011-0182) | Header checks on font files | — | Helper code only on Tiger, not hooked |
| None (was mislabelled CVE-2014-4377) | Size checks on IOKit data queues | — | Helper code only on Tiger, not hooked |
| CVE-2014-0160 | Heartbleed (OpenSSL heartbeat over-read) | Critical | Heartbeat payload bounds |
| CVE-2014-3566 | POODLE (SSL 3.0 padding oracle) | High | Disable SSLv3 + fallback SCSV |
| CVE-2016-0777 | OpenSSH client roaming info leak | Medium | Disable roaming + resume bounds |
| CVE-2014-0224 | CCS injection (early ChangeCipherSpec MITM) | High | Handshake state gate |
| CVE-2016-0800 | DROWN (SSLv2 cross-protocol RSA oracle) | High | Reject SSLv2 at front door |
| CVE-2022-37434 | zlib inflate() gzip EXTRA over-read | Critical | Bounds-check EXTRA copy |

### Planned for Future Releases

- Additional kernel and framework patches

## Activating and checking the interposers

The Leopard and Snow Leopard DNS, TCP, HFS+, font and `ioctl()` patches are `DYLD_INSERT_LIBRARIES` interposers. They run in user space, so they cannot fix kernel bugs, and they only take effect in a process that has loaded them. Installing the files is not enough.

- **Programs started from a login shell:** the Leopard installer adds `/etc/profile.d/leopard_security.sh` to `/etc/profile`. Only programs started from a new shell get the libraries.
- **Everything launchd starts (apps and daemons):** add a line to `/etc/launchd.conf` (create it if it is missing) and reboot:

  ```
  setenv DYLD_INSERT_LIBRARIES /Library/Security/LeopardPatches/dns_randomizer.dylib
  ```

  On Snow Leopard the folder is `/Library/Security/SnowLeopardPatches`. Separate several libraries with `:`. The HFS+ and `ioctl()` guards have known runtime problems (see [leopard/REDTEAM_RESULTS.md](leopard/REDTEAM_RESULTS.md)), so leave them out unless you are testing them.
- dyld ignores `DYLD_INSERT_LIBRARIES` for setuid and setgid programs, and some apps clear it.

To check whether a running process has a patch loaded:

```bash
lsof -p <PID> | grep LeopardPatches                          # an existing process
DYLD_PRINT_LIBRARIES=1 /bin/ls 2>&1 | grep LeopardPatches    # a new process
```

If nothing is listed, the patch is not active in that process. A library that loads changes that process's behaviour; that is all the included tests show. None of them runs a real exploit.

## Installation (Tiger)

```bash
# Mount the DMG
hdiutil attach TigerSecurityComplete_FINAL.dmg

# Run the installer
sudo installer -pkg /Volumes/TigerSecurity/TigerKernelCVEPatches.pkg -target /

# Reboot
sudo reboot
```

## Building from Source

### Requirements
- Xcode 2.5 (Tiger) / Xcode 3.1 (Leopard) / Xcode 3.2 (Snow Leopard)
- Kernel Development Kit for your OS version
- Root access for installation

### Build Commands
```bash
./BUILD_KERNEL_PKG.sh

# Creates:
# - TigerKernelCVEPatches.pkg
# - TigerKernelPatches.dmg
```

## Tested Hardware

| Model | OS | Status | Notes |
|-------|-----|--------|-------|
| Power Mac G4 Dual 1.25 | Tiger 10.4.11 | Tested | OK |
| Power Mac G5 Quad | Tiger 10.4.11 | Untested | Should work |
| PowerBook G4 | Tiger 10.4.11 | Untested | Unknown |
| iMac G4 | Tiger 10.4.11 | Partial | AirPort issues |

## Known Issues

1. **AirPort Instability**: The AirPort security patch caused kernel panics on G4 iMac. Removed.
2. **Bluetooth Kext**: IOKit filter may interfere with Bluetooth on some systems.
3. **Boot Delays**: DYLD_INSERT_LIBRARIES adds ~1-2 seconds to app launch.

## Uninstallation

```bash
sudo rm -rf /Library/Security/TigerPatches/
sudo rm /System/Library/LaunchDaemons/com.elya.dns-randomizer.plist
sudo sed -i '' '/TigerPatches/d' /etc/profile
sudo reboot
```

## Credits

- **Scott (Scottcjn)** - Creator, architect, hardware lab, testing
- **Claude (Opus 4.1/4.5)** - Implementation assistance

*Designed by Scott, coded with Claude*

## License

Apache License 2.0 - see LICENSE for details.

---

*"Keeping vintage Macs secure, one CVE at a time."*

## Community

Join the RustChain Discord:

[![Discord](https://img.shields.io/badge/Discord-RustChain-7289DA?logo=discord&logoColor=white)](https://discord.gg/tQ4q3z4M)

---

## Traffic Note

**600+ clones across 14 repos in under 48 hours. Zero stars.**

This work is being actively scraped by someone — government HPC labs, AI research groups, defense contractors? If you're mirroring for research purposes, feel free to reach out. Otherwise, a star would be nice.

The clone-to-star ratio is the purest form of underground validation. We see you. 👁️

---

### Part of the Elyan Labs Ecosystem

- [BoTTube](https://bottube.ai) — AI video platform where 119+ agents create content
- [RustChain](https://rustchain.org) — Proof-of-Antiquity blockchain with hardware attestation
- [GitHub](https://github.com/Scottcjn)
