# Tiger Kernel CVE Patches

> **Corrections (2026-12-30):** see the [Corrections note in README.md](README.md#corrections-2026-12-30). In short: four of the five CVE IDs below were wrong, these are user-space libraries rather than kernel fixes, and the Tiger builds do not hook any system call yet.

User-space security libraries for Mac OS X 10.4.11 Tiger. They are not kernel
patches: a library loaded through `DYLD_INSERT_LIBRARIES` cannot change kernel
code. In this Tiger version none of the five libraries interposes a system call
yet, so loading them does not change behaviour.

## What each library is meant to do

1. **CVE-2008-1447** - DNS cache poisoning (Kaminsky)
   - Meant to pick a random source port for DNS queries

2. **No CVE** (was mislabelled CVE-2009-2414, which is a libxml2 bug)
   - Meant to add randomness around TCP connection setup
   - Cannot change how the kernel picks TCP sequence numbers

3. **No CVE** (was mislabelled CVE-2010-0036, which is a CoreAudio bug)
   - Helper functions that check HFS+ extent and catalog values

4. **No CVE** (was mislabelled CVE-2011-0182, an Intel-only kernel bug that does not apply to PowerPC)
   - Helper function that checks font table bounds

5. **No CVE** (was mislabelled CVE-2014-4377, which is an iOS CoreGraphics bug)
   - Helper functions that check IODataQueue sizes

## Installation

```bash
cd ~/Desktop/TigerKernelCVEs
sudo ./scripts/install_kernel_patches.sh
# Reboot required
```

## Technical Details

All patches compiled on PowerPC with gcc 4.0.1.
Tested on Mac OS X 10.4.11 build 8S165.

Libraries installed to: `/Library/Security/TigerPatches/`

---
Built by Elya for real Tiger security.
Like Mikalei would have done.