---
author:
- Claude
- Rik Kabel
title: Known issues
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

Every documented issue, workaround and deferred item in this config that
affects both hosts, gathered from the comments that describe them. The
comments are still where the full reasoning lives; this file points at them
(by file, not line: lines move) and says whether each one is still live.
Hardware and anything only one host has are in
`docs/known-issues-nostrum.md` and `docs/known-issues-datum.md`.

History: datum-config's file (2026-10-18), cut down for nostrum on
2026-11-28; split into this file and the two host files on 2026-12-21,
when the two configs merged.

Last reviewed: 2026-12-21.

## 1. Waiting on upstream: temporary, with a removal condition

### Zotero disabled: its Firefox ESR 140 engine is end-of-life
- **Where:** `home/modules/productivity/office.nix`
- **What:** Zotero 10 runs on Firefox ESR 140. nixpkgs first dropped ESR
  140 (NixOS/nixpkgs#568692), then brought it back as a prebuilt binary
  for Zotero (NixOS/nixpkgs#572466, 2026-10-15). ESR 140 reached
  end-of-life on 2026-10-13, so nixpkgs marks
  `firefox-esr-140-bin-unwrapped` insecure and refuses to evaluate
  `pkgs.zotero`.
- **Decision (2026-11-01, on datum):** wait rather than allow it through
  `permittedInsecurePackages`. Zotero renders web content with that engine,
  and it would get no further security fixes.
- **Remove when:** a Zotero release on a supported ESR reaches
  nixos-unstable and `pkgs.zotero` evaluates without an insecure-package
  exception. Then uncomment it and drop the comment.

### Umbriel ignores `default_fullscreen` for sdl-freerdp
- **Where:** `home/modules/desktop-integration/umbriel.nix` (window_rule for sdl-freerdp)
- **What:** the window rule uses `default_maximize_to_edges` instead, and
  Ctrl+Alt+Return switches to real fullscreen.
- **Upstream:** noctalia-dev/umbriel#422, open as of 2026-10-12.

## 2. Accepted risks with a guard in place

### noctalia / umbriel on their own pinned nixpkgs
- **Where:** `flake.nix`, `home/modules/desktop-integration/noctalia.nix`,
  `modules/nixos/desktop/umbriel.nix`
- **Risk:** if their glibc is older than ours, the system's Mesa fails to
  load ("eglGetDisplay failed"). This broke the shell on datum on
  2026-09-29 (noctalia-dev/noctalia#4668, closed).
- **Guard:** an eval-time assertion that their glibc is at least ours, so a
  stale pin fails the nightly build instead of the session.
- **Review:** only if the assertion starts firing often.

## 3. Deferred or not yet done

### Thunderbird accounts are not declarative
- **Where:** `home/modules/productivity/thunderbird.nix`
- **What:** SMTP + NNTP + RSS could never all be declared at once, so the
  accounts are managed by hand (on nostrum they arrived with the home
  copied from datum). The commented-out block is kept as a reference, and **its
  password entries were never tested**.

### Syncthing GUI has no credentials
- **Where:** `home/modules/productivity/syncthing.nix`
- **What:** deliberate, because it binds to loopback only. The comment says
  to wire `guiCredentials.passwordFile` to sops if that ever changes.

### Firmware updates are manual
- **Where:** `modules/nixos/firmware.nix`, `deploy.sh`
- **What:** fwupd only runs the daemon. Updates go through `deploy.sh`'s
  prompt or `fwupdmgr` by hand (datum, deployed from nostrum, has no
  `deploy.sh` run: `fwupdmgr` there). nostrum's BIOS is on LVFS (HP's V70
  family, as a UEFI capsule applied at reboot, on AC only; checked
  2026-12-27, current at 01.13.01). A BIOS update changes PCR 7: after
  it, unlock with the passphrase once and re-enroll TPM2 (see "The TPM2
  PIN breaks after a BIOS or dbx update" below). nostrum's dbx is kept
  out of fwupd (`hosts/nostrum/default.nix`). A failed dbx update stays
  in fwupd's history, reported as "not updated correctly" at every
  `fwupdmgr update`, and `fwupdmgr clear-results` can't remove it ("failed
  to find"): it only looks up devices fwupd tracks, and the dbx is
  hidden. Delete the row instead, with fwupd stopped: `DELETE FROM
  history WHERE device_id='<id>'` in `/var/lib/fwupd/pending.db` (sqlite3
  as root; the id is in `fwupdmgr get-history --json`). Done 2026-12-27
  for the 2026-12-10 attempt.

## 4. Workarounds for upstream behaviour (no removal condition)

These are stable fixes for upstream quirks, not tracked bugs. Listed so they
can be rechecked after big upstream changes.

| Workaround | Where | Recheck when |
|---|---|---|
| Noctalia's user unit forced onto `umbriel-session.target` (`mkForce`), otherwise it would start in any systemd session | `home/modules/desktop-integration/noctalia.nix` | the HM module gains a target option |
| btrbk lockfile in `/var/lib/btrbk`, plus `onFailure` added to the generated unit by name | `modules/nixos/backups.nix` | the btrbk module grows an onFailure hook |
| `.rdp` MIME type shipped as a package, because nothing runs update-mime-database on `~/.local/share/mime` | `home/modules/desktop-integration/sdl-freerdp.nix` | — |
| greetd's command set by hand with `XDG_DATA_DIRS` = session dirs, because the nixpkgs noctalia-greeter module doesn't pass them and the greeter finds no sessions | `modules/nixos/desktop/noctalia-greeter.nix` | NixOS/nixpkgs#582861 is fixed |
| `gcr-ssh-agent` disabled so 1Password owns `SSH_AUTH_SOCK` | `modules/nixos/onepassword.nix` | — |
| ConTeXt LMTX wrappers avoid `exec -a` (luametatex finds its root by its own path) | `pkgs/context-lmtx/default.nix` | — |

## 5. Known limitations and gotchas

Permanent, documented caveats; nothing to fix. Here so they're in one place.

- **No battery charge thresholds** on either HP: their ACPI batteries
  expose no `charge_control_*` files (nostrum checked under Fedora,
  2026-11-28), so both always charge to 100%.
  `modules/nixos/power-management.nix`
- **The login keyring has a blank password**, set by hand in Seahorse
  (datum 2026-10-14; nostrum again on 2026-12-30). A biometric login
  (fingerprint on nostrum, face on datum) has no password to give it, so
  if the keyring ever gets one again, those logins leave it locked and
  Maestral stalls. Since 2026-12-30 login and greetd pass the keyring no
  password at all (`modules/nixos/desktop/shared-services.nix`). Before,
  a mistyped password followed by a fingerprint could unlock, or create,
  the keyring with the mistyped one: nostrum's had ended up with a
  password nobody knew (the old file is
  `~/.local/share/keyrings/login.keyring.locked-20261230`; Seahorse isn't
  installed, `nix run nixpkgs#seahorse`). If no keyring exists, the first
  app to store a secret prompts for one: leave it blank. Check it's blank:
  `head -c 9 ~/.local/share/keyrings/login.keyring` prints `[keyring]`.
  `modules/nixos/users/default.nix`
- **The TPM2 PIN breaks after a BIOS or dbx update** (PCR 7 changes). Use the
  passphrase once, then re-enroll; the command is in the host's
  `hosts/<host>/disko-config.nix`.
- **`/var/lib/sbctl` is preserved and backed up** on both hosts, but losing
  it isn't fatal: turn Secure Boot off, create new keys, re-enroll.
  `modules/nixos/secure-boot.nix`
- **Passwords are immutable (`mutableUsers = false`).** `passwd` appears to
  work but is undone at the next switch or boot. Change rik's or root's
  password through sops and rebuild; the procedure is in
  `modules/nixos/users/default.nix`. If sops can't decrypt at activation,
  both accounts are locked until it can.
- **UIDs/GIDs are pinned** (rik 1000, group rik 986), the same on both
  hosts, so a home restored from either backup keeps its ownership.
  Changing them means a manual chown. `modules/nixos/users/rik.nix`
- **The rustic repository is shared by both hosts.** Every restore and
  snapshot listing needs `--filter-host <host>`, or it can pick up the
  other host's data. The weekly prune runs on nostrum only
  (`local.backups.prune`). `modules/nixos/backups.nix`, `flake.nix`
  (reinstall recipe)
- **Secrets: one file per scope.** `secrets/common.yaml` is encrypted to
  both hosts' age keys, `secrets/<host>.yaml` to that host's key only
  (`.sops.yaml`). Adding a recipient means `mksecrets` (re-encrypts from
  the staging copy). A host whose key can't decrypt its files at
  activation boots with no secrets: check with `sops -d` on that host
  before deploying a change to the recipients.
- **statix W20 in `backups.nix`** is accepted on purpose.
- **Hidden dependency:** the backup share's `5cd-rack.local` lookup needs
  avahi, which is enabled in `printing.nix`, not in `backups.nix`.
- **`olde-toplevel.sh` matches names heuristically**, so it can miss
  packages, and it subtracts hand-listed packages that are also platform
  defaults (curl, openssh).

### Manual pin bumps
- lanzaboote: release tag, bumped by hand. `flake.nix`
- context-lmtx: bump `version`, rebuild, paste the new hash.
  `pkgs/context-lmtx/default.nix`

## 6. Defects and stale comments

None of these were documented as issues; they turned up while reading.

- **`WLR_NO_HARDWARE_CURSORS = "1"`** in
  `modules/nixos/system-environment.nix`. The comment says it's for virtual
  machines; both hosts are bare metal. With NVIDIA cards in both it may
  matter for offloaded windows, so check before removing it.
- **Stale comment** at the top of `modules/nixos/remote-builder.nix`: it
  says noctalia "builds from source now that its input follows our
  nixpkgs". That stopped being true on 2026-10-15, when noctalia came off
  `follows`.
- **Unfinished comment** in `home/modules/shell/zsh.nix`: "dummy address
  to satisfy" what?
- **Old header paths** (`~/Projects/datum-config/…`, from before the
  `modules/` layout) in `modules/nixos/bluetooth.nix`,
  `modules/nixos/backups.nix`, `home.nix`.
- **`hosts/nostrum/hardware-configuration.nix`** points at
  `/etc/nixos/configuration.nix`. That's the generator's boilerplate and
  harmless, but the path doesn't exist here.
