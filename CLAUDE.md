# This repo

- One flake for Rik's two NixOS machines (merged 2026-12-21; plan and
  history in `~/Projects/manage/nix-config-merge-plan.md`):
  - **nostrum**, the production laptop. The repo lives here
    (`~/Projects/nix/nix-config`, GitHub `Amphiboly/nix-config`), and nostrum
    builds and deploys both hosts.
  - **datum**, the testing laptop. It has no working copy of the repo
    (`local.repo = null`): it is built on nostrum and deployed from there
    with `deploy-datum`. Its old repo (`datum-dotfiles`) is archived.
- Hosts: `nixosConfigurations.nostrum` and `nixosConfigurations.datum`
  (`flake.nix`), composed in `hosts/<name>/`.
- OS: NixOS, unstable channel. Fully flake-based. There is no
  `/etc/nixos/` on either host — the directory does not exist, so anything
  that falls back to channels or `<nixos-config>` will fail.
- Known issues: `docs/known-issues.md` (both hosts),
  `docs/known-issues-nostrum.md`, `docs/known-issues-datum.md`.

# What both hosts share

- Disk: managed by disko (`hosts/<name>/disko-config.nix`): LUKS around
  btrfs, unlocked at boot by TPM2 + PIN (PCR 7, so it depends on Secure
  Boot), with the passphrase and a recovery key as fallbacks; all in
  1Password, per host. The initrd is systemd-based (nixpkgs' default; the
  repo doesn't set `boot.initrd.systemd.enable`), so systemd-cryptsetup
  does the unlock. Its crypttab options (`tpm2-device=auto`, `tries=0`)
  live in the disko file; `tries=0` matters, see the comment there. After a
  BIOS or dbx update the PIN may stop working: use the passphrase once,
  then re-enroll (command in the disko header).
- Impermanence: the root subvolume `@` is wiped at every boot. An initrd
  unit moves it to `/mnt/btrfs-root/old_roots/` (kept 14 days) and
  creates an empty one. What survives is in `/persist` (`@persist`),
  bind-mounted or symlinked back into place by nix-community/preservation,
  configured in `modules/nixos/impermanence.nix` (options under
  `local.impermanence`); that is the only module that knows about
  `/persist`. A feature module with state of its own adds it to
  `local.stateDirectories` (`modules/nixos/local.nix`), which covers both
  preservation and the backup. `/nix`, `/home` and `~/Dropbox` are
  separate subvolumes and untouched. So: state written anywhere else on
  `/` (a key from `ssh-keygen`, a file under `/var/lib`, root's dotfiles)
  is gone after the next reboot. Make it declarative, put secrets in sops,
  or add it to `local.stateDirectories`. A switch that adds a mount whose
  device or subvolume doesn't exist yet drops the running system into
  emergency mode; for anything like that, stage it for boot and reboot.
  How it was built up (on datum): `IMPERMANENCE-PLAN.md`.
- Boot: Secure Boot ON, via lanzaboote (`modules/nixos/secure-boot.nix`)
  with each host's own sbctl keys in `/var/lib/sbctl` plus Microsoft's
  (nostrum's A500 option ROM needs Microsoft's UEFI CA). Lanzaboote
  replaces systemd-boot (`boot.loader.systemd-boot.enable` is mkForced
  off). The ESP holds signed stubs; the kernel itself shows as unsigned in
  `sbctl verify`, which is expected (the stubs check it by hash). The
  NVIDIA modules load with Secure Boot on: lanzaboote doesn't enforce
  module signatures. Never "Clear All Secure Boot Keys" casually; it wipes
  dbx too. If a host won't boot, turning Secure Boot off in the BIOS is
  the safe fallback.
- Desktop: one per host since 2027-01-01. `local.shell.name` (Home Manager,
  `home/modules/desktop-integration/shell.nix`) tells shared modules which.
  rik's Umbriel config (`umbriel.nix` there) serves both. datum's desktop is
  Pollen; see its section below. nostrum's is Umbriel + Noctalia, the only
  session, behind noctalia-greeter (greetd;
  `modules/nixos/desktop/noctalia-greeter.nix`). Two PAM services front
  nostrum's screens:
  - The login screen is `greetd`. greetd runs the PAM conversation for
    noctalia-greeter, and its stack is `substack login` with auth spelled
    out instead (below).
  - Noctalia's lock screen is `login`, hardcoded in noctalia. Console
    logins use it too.

  `login` has no pam_fprintd: Noctalia's lock screen drives
  the reader itself over D-Bus (touch, no Enter), and the two can't share
  the sensor. greetd's auth is login's rules with pam_fprintd after
  pam_unix: a typed password logs in and unlocks the keyring; Enter on an
  empty field, then touch. Every other stack has it. See `fingerprint.nix`.
- Secrets: sops-nix, age, one key per host (1Password "SOPS Age Key -
  nostrum" / "SOPS Age Key - datum"); there is no shared admin key.
  `secrets/common.yaml` is encrypted to both hosts, `secrets/<host>.yaml`
  to that host only (`.sops.yaml`). Plaintext staging is
  `~/Projects/nix/secrets.dec/` (never synced); `mksecrets` encrypts it into
  `secrets/`. Before deploying a change to the recipients, check on the
  host that its key decrypts (`sops -d`): a host that can't decrypt boots
  without secrets.
- Single user: rik. The guest account was removed on 2026-12-21.
- Builds: nostrum builds locally and offloads to nobody. It is datum's
  remote builder, through the restricted `nixremote` user
  (`modules/nixos/build-host.nix`; datum's side is `remote-builder.nix`).
- Nightly (`modules/nixos/nightly-upgrade.nix`, nostrum only): at 03:00 on
  AC, one `nix flake update`, builds of both hosts, the lock committed
  locally (never pushed), both staged for their next boot — datum through
  `deploy-datum`'s activator, best effort. One mail with the changes per
  host.

# nostrum

- Hardware: HP ZBook Firefly 16 G10, i7-1355U, 64 GB, 1 TB NVMe (WD SN810),
  Intel Iris Xe (00:02.0) plus NVIDIA RTX A500 Laptop GPU (Ampere, 01:00.0),
  Intel AX211 Wi-Fi/BT (interface `wlp0s20f3`), HP 5MP RGB+IR camera
  (`30c9:0096`), Synaptics fingerprint reader (`06cb:00f0`), discrete Nuvoton
  TPM 2.0. BIOS: HP V70 Ver. 01.13.01 (2026-07-08), with HP Sure Start.
- GPU: the Iris Xe drives the panel and the desktop; the A500 is
  render-offload only (`nvidia-offload <cmd>`), NVIDIA open kernel modules
  from `nvidiaPackages.stable`, fine-grained runtime D3 so it sits in D3cold
  when idle. TLP must leave the GPU and its root port (00:06.0) on
  `auto`; see `modules/nixos/dgpu-a500.nix`.
- Authentication: fingerprint (fprintd, `modules/nixos/fingerprint.nix`),
  `sufficient` ahead of the password. No face auth on nostrum.
- Deploys datum (`modules/nixos/deploy-host.nix`) and runs the nightly.

# datum

- Hardware: HP Spectre x360 15-ch00x (since 2026-10-12), i7-8550U, NVIDIA
  MX150, 16 GB, 1 TB NVMe, TPM 2.0, Intel AX210 Wi-Fi/BT (interface
  `wlp59s0`, no config needed). Firmware: AMI Aptio with HP consumer
  menus; Secure Boot lives under System Configuration → Boot Options.
- GPU: the MX150 is unused: nouveau blacklisted, the card and its root
  port (00:1c.0) runtime-suspended to D3cold through TLP
  (`modules/nixos/dgpu-mx150.nix`; history in docs/known-issues-datum.md).
- Desktop: Pollen (github:noctalia-dev/pollen, unreleased, tracks main):
  Umbriel, the shell, Settings, Luciole and the login and lock screen from
  one repo. System half in `modules/nixos/desktop/pollen.nix`, per-user half
  in `home/modules/desktop-integration/pollen.nix`. No binary cache; it
  compiles on nostrum. No greetd: `pollen-login` is the display manager.
  What Settings changes lands in `~/.local/state/pollen/` and wins over the
  repo's files. PAM:
  - `pollen-login` (login screen) and `pollen-unlock` (lock screen) are
    login's rules with Gaze moved after the password: type it, or Enter on an
    empty field, then look. Don't point either at `login`, where Gaze is
    first: both start PAM by themselves, so the face would undo a lock or a
    logout at once. Gaze's rule needs `local` there, or it skips
    `pollen-login` without a word.
  - `pollen-login-greeter` opens the login screen's own session.
- Authentication: GunduLabs Gaze (`gazed` daemon + `pam_gaze.so`), see
  `modules/nixos/facial-auth.nix`. Camera: the built-in HP Wide Vision FHD
  (SunplusIT, `0408:5251`), one USB device with colour MJPEG up to 1080p
  (`/dev/video0`) and IR 352x352 GREY (`/dev/video2`). Gaze uses both: IR
  pinned as `usb:0408:5251`, RGB as `/dev/video0` (its `usb:` resolver
  skips MJPEG-only nodes). The IR emitter strobes by itself whenever the
  IR stream starts, so `emitter_enabled` stays off. Details and
  measurements are in `facial-auth.nix`.
- Deployed from nostrum (`modules/nixos/deploy-target.nix`): root accepts
  one key, from nostrum's tailnet addresses only. Don't edit files on datum;
  change this repo and deploy.

## Rebuilding

nostrum, with `nh` (what `deploy.sh` drives), from the repo root:

    nh os switch .

or plain nixos-rebuild with an explicit flake ref:

    sudo nixos-rebuild switch --flake .#nostrum

A bare `nixos-rebuild switch` does NOT work — it drops to legacy channel
mode and dies looking for `<nixos-config>`.

datum, from nostrum:

    deploy-datum [boot|switch|test|dry-activate]     (default: boot)

It builds as rik, then a sudo step copies the closure to datum as root and
activates it there. `boot` is the default: reboot datum to pick it up. If
datum ever refuses the deploy key (say its config was rolled back to one
without `deploy-target.nix`), switch it from GitHub on datum itself:
`sudo nixos-rebuild boot --flake github:Amphiboly/nix-config/<rev>#datum`.

# Technical Constraints & Guidelines

- PAM: keep the password a working fallback in every stack. Biometric rules
  go in as `sufficient` ahead of `pam_unix`. Do not assign literal `order`
  numbers — offset from a neighbouring rule, since nixpkgs renumbers between
  releases.
- Fingerprints (nostrum) live on the sensor (match-on-chip); fprintd keeps
  only its index in `/var/lib/fprint`. Enroll with `fprintd-enroll`, check
  with `fprintd-verify`.
- Gaze packaging (datum): do NOT write a custom derivation or overlay for
  it. Upstream ships a flake with `packages.*` and a full
  `nixosModules.default` (systemd unit, D-Bus and polkit policy, PAM
  wiring). It is a flake input; configure it through `services.gaze.*`.
  Never `curl | sh`. Its ML models download on first use into
  `/var/cache/gaze` (the daemon runs with `ProtectSystem=strict`).
- `gaze doctor`: run it as rik from datum's graphical session, not with
  sudo (under sudo it looks for root's PipeWire session and reports a
  meaningless error). Two lines are expected: the "State storage" warning
  and "Keyring: off". The warning is only doctor running as rik: it can't
  stat inside `/var/lib/gaze` (root, 0700), and an unreadable path counts
  as "could not verify". gazed makes the same check as root at startup and,
  since 0.7.0, sees btrfs on LUKS as encrypted: no storage warning in
  `journalctl -u gazed` means all is well. If it ever claims `pam_gaze.so is not installed`, that is
  false: NixOS references PAM modules by store path. Do not "reinstall the
  base package".
- NVIDIA: don't add nouveau back on nostrum or set udev runtime-PM rules
  for either GPU; TLP overrides udev. Runtime PM for the cards goes through
  TLP's `RUNTIME_PM_ENABLE` in `dgpu-a500.nix` / `dgpu-mx150.nix`.
- 1Password: installed via `programs._1password{,-gui}`, not `home.packages` —
  the GUI needs a setuid browser-support helper and a polkit policy. It also
  owns the SSH agent; `services.gnome.gcr-ssh-agent` is deliberately disabled.
  The agent only listens while the app is running, hence the autostart entry.
  Its keys are in the "1Password" vault, which `agent.toml` names.

# Architecture

- Target: modular dendritic structure, one app/tool per file. System modules in
  `modules/nixos/`, Home Manager modules in `home/modules/`. Composition:
  `hosts/common.nix` imports what every host has; `hosts/<name>/default.nix`
  imports it plus that machine's own files and feature modules, and sets
  its `local.*` options (`modules/nixos/local.nix`); `hosts/<name>/home.nix`
  holds its Home Manager differences (outputs, scaling, Syncthing peers).
  Modules never test `networking.hostName`; a host difference becomes an
  option or a separate module that only some hosts import.
- Keep system-level settings in NixOS modules and user-level ones in Home
  Manager modules. Home Manager runs only as the NixOS module, for rik
  (the standalone `homeConfigurations` went with the guest account on
  2026-12-21), so a home change needs a system rebuild (or a deploy, for
  datum). Home Manager modules may read `osConfig` (`local.*`, the host
  name); they aren't meant to work outside this flake. Passwords: `users.mutableUsers = false`, so they are
  admin-managed sops hashes; see `modules/nixos/users/default.nix`.

# Architectural Rules

- Avoid multi-file global rewrites in a single command.
- Validate incrementally with `nix eval` or `nix flake check` before
  rebuilding. Build both hosts when a shared module changes
  (`nix build .#nixosConfigurations.datum.config.system.build.toplevel`).
- Statix and deadnix are installed and should be used. For shell scripts
  (`deploy.sh` and the like), so is shellcheck.
  - Known, accepted statix warning: W20 (repeated `systemd` key) in
    `modules/nixos/backups.nix`. Ignore it. The separate `systemd.*`
    assignments are intentional (each unit sits with its section), and the
    reason is commented at the first one. Don't merge them to silence statix.
- Use the `mcp-nixos` tool to query accurate package names, options, and Home Manager attributes before suggesting changes.
