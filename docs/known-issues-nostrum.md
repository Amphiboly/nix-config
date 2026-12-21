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
- **Check:** enroll (`fprintd-enroll`), then sudo, polkit, the lock screen
  and the greeter: Enter on an empty field, touch. The greeter must ask
  once (greetd's own fprintAuth is off; it comes through `substack login`).
  How noctalia-greeter and the lock screen show pam_fprintd's prompts is
  unknown until then.
- **Before the wipe:** `fprintd-delete rik` on Fedora, so the sensor holds no
  prints fprintd doesn't know about.

### TPM2 + PIN unlock
- **Where:** `hosts/nostrum/disko-config.nix`
- **Check:** enrolment against PCR 7 after Secure Boot is on with nostrum's
  keys; one reboot with the PIN; then the recovery key once.

## 2. Workarounds for upstream behaviour (no removal condition)

| Workaround | Where | Recheck when |
|---|---|---|
| TLP `RUNTIME_PM_ENABLE` for the GPU and its root port, because TLP's profile writes override udev's runtime-PM rules | `modules/nixos/dgpu-a500.nix` | TLP's default driver denylist covers nvidia |
