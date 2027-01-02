# hosts/nostrum/default.nix
#
# nostrum: HP ZBook Firefly 16 G10, i7-1355U, 64 GB, Iris Xe + RTX A500.
# Rik's production laptop; installed 2026-12-10.
#
# What every host has is in ../common.nix. This file adds only what is
# nostrum's own: its hardware and disk files, its secrets, the feature
# modules only it has, and its local.* settings.
_: {
  imports = [
    ../common.nix

    # Hardware & Platform
    ./hardware-configuration.nix
    ./laptop-configuration.nix
    ../../modules/nixos/dgpu-a500.nix # RTX A500, render offload only

    # Disk layout (disko), LUKS unlocked by TPM2 + PIN
    ./disko-config.nix

    # nostrum's own secrets (syncthing identity, password hashes, ...)
    ./secrets.nix

    # Login by fingerprint (Synaptics 06cb:00f0); no face auth here.
    ../../modules/nixos/fingerprint.nix

    # Desktop: Umbriel (compositor) + Noctalia (shell, per-user: home.nix)
    # is the only session, behind noctalia-greeter. COSMIC and
    # cosmic-greeter were the desktop and login screen until 2026-11-03
    # (tag last-cosmic).
    ../../modules/nixos/desktop/noctalia-greeter.nix
    ../../modules/nixos/desktop/umbriel.nix
    # File manager: Luciole (Noctalia's) since 2026-11-16. Strata was on
    # trial 2026-11-14..16 (git history); thunar.nix before that.
    ../../modules/nixos/desktop/luciole.nix

    # datum's remote builder (the nixremote user).
    ../../modules/nixos/build-host.nix

    # Deploys datum from here (deploy-datum; datum: deploy-target.nix).
    ../../modules/nixos/deploy-host.nix

    # The nightly flake update runs here only: this is where the repo is.
    # (Staging datum's next boot too is phase 5 of the merge plan.)
    ../../modules/nixos/nightly-upgrade.nix
  ];

  networking.hostName = "nostrum";

  # rik's nostrum-only Home Manager settings: displays, Syncthing peers,
  # the Windows guest's RDP profile.
  home-manager.users.rik.imports = [./home.nix];

  # nostrum prunes the shared backup repo (since its cutover, 2026-12-10).
  local.backups.prune = true;

  # UEFI dbx is kept out of fwupd (2026-12-11). nostrum's dbx is Microsoft's
  # 20260707 list (291 entries) plus 156 older revocations appended under
  # nostrum's own KEK (2026-12-10, conversion-plan.md phase 5; files in
  # ~/dbx-append/). fwupd identifies dbx by checksum, can't match this
  # list, and keeps offering "0 -> 20260707", which adds nothing but would
  # still change PCR 7 and break the TPM2 + PIN unlock.
  # For a genuinely newer dbx release: comment these out, rebuild,
  # `systemctl restart fwupd` (a switch rewrites fwupd.conf but doesn't
  # restart the daemon, which reads it only at start),
  # `fwupdmgr update 362301da643102b9f38477387e2193e57abaa590`, check that
  # the dbx still holds the old 447 entries, reboot (LUKS passphrase once),
  # re-enroll TPM2 with `--wipe-slot=tpm2`, then restore this setting
  # (rebuild and restart fwupd again).
  # The three GUIDs are fwupd's UEFI dbx device's (`fwupdmgr get-devices`).
  services.fwupd.daemonSettings.DisabledDevices = [
    "b844d6d5-0977-5bd1-b88d-679a3233be89"
    "f8ba2887-9411-5c36-9cee-88995bb39731"
    "d07ff664-b0e1-5f4e-a723-d7fbcbfcb94f"
  ];
}
