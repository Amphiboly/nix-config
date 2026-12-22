---
author:
- Claude
- Rik Kabel
title: Known issues: nostrum
date: 2026-12-21
lang: en-US
whitespace: medium
layout: |
  width=middle,backspace=1.5in,cutspace=1.5in, |
  height=middle,topspace=0.75in,bottomspace=0.75in
mainfont: libertinus sans
linesize: 13.5pt
fontsize: 11pt
pagenumbering: location=margin
...

nostrum's own issues: its hardware, and what only its config has. What
both hosts share is in `docs/known-issues.md`. As there, entries point at
the comments that hold the full reasoning.

Last reviewed: 2026-12-21.

## 1. Hardware: to check after the install

Nothing here has run on nostrum under NixOS yet. Each item is a check for the
first days (also in `~/Projects/manage/nostrum/conversion-plan.md`, phase 5).

### NVIDIA RTX A500: offload and runtime D3
- **Where:** `modules/nixos/dgpu-a500.nix`
- **Check:** `nvidia-smi`; `nvidia-offload glxinfo -B` names the A500;
  with the GPU idle, `/proc/driver/nvidia/gpus/*/power` says runtime D3
  enabled and `/sys/bus/pci/devices/0000:01:00.0/power_state` reads
  `D3cold`; `sudo tlp-stat -e` shows `auto` on 00:06.0 and 01:00.0.
- **If it stays in D0:** TLP's `RUNTIME_PM_ENABLE` isn't taking (it is
  what beat udev on datum), or something holds the card open.
- **2026-12-10:** offload works; runtime D3 read `Not supported` with
  the A500 stuck in D0 (about 4 W). Cause: since Linux 7.3 kthreads start
  in an empty nullfs root, so the driver's `nv-probe` kthread can't open
  the GPU's sysfs `config` file and silently disables runtime D3
  (NVIDIA/open-gpu-kernel-modules#1507). Fixed for 620.73.04 with the
  community patch from #1512 in `dgpu-a500.nix`; D3cold confirmed after a
  reboot the same day.
- **2026-12-13:** nixpkgs ships 620.85.02, which has NVIDIA's fix. Running
  it unpatched since the 2026-12-12 boot: `Enabled (fine-grained)`,
  `D3cold`. The patch, its version guard and the `patchPins` entry were
  removed.

### Fingerprint reader in the greeter and lock screen
- **Where:** `modules/nixos/fingerprint.nix`,
  `modules/nixos/desktop/noctalia-greeter.nix`
- **2026-12-22:** the lock screen used the reader twice: Noctalia's own
  fingerprint code over fprintd's D-Bus API, and pam_fprintd in `login`
  through noctalia-pam-helper when Enter was pressed. Noctalia kills the
  helper after 30 s; killed in mid-scan, it left fprintd unable to close
  the sensor ("transfer timed out", then "Device 06cb:00f0 is already
  open"), and no fingerprint worked anywhere until `systemctl restart
  fprintd` (2026-12-17 and 2026-12-21). Fix: no pam_fprintd in `login`.
  greetd, whose stack only had `substack login`, takes login's auth rules
  with pam_fprintd after pam_unix. (First try, pam_fprintd ahead of the
  substack: a typed password sat unread until a touch, and the keyring
  stayed locked.)
- **Check after the switch:** lock screen: touch, no Enter. Greeter: typed
  password logs in with no touch and unlocks the keyring; Enter on an
  empty field, then touch. sudo and polkit as before. If it
  wedges again: `journalctl -u fprintd -b | grep 'already open'`, then
  `sudo systemctl restart fprintd`.

### TPM2 + PIN unlock
- **Where:** `hosts/nostrum/disko-config.nix`
- **Check:** enrolment against PCR 7 after Secure Boot is on with nostrum's
  keys; one reboot with the PIN; then the recovery key once.

## 2. Workarounds for upstream behaviour (no removal condition)

| Workaround | Where | Recheck when |
|---|---|---|
| TLP `RUNTIME_PM_ENABLE` for the GPU and its root port, because TLP's profile writes override udev's runtime-PM rules | `modules/nixos/dgpu-a500.nix` | TLP's default driver denylist covers nvidia |
