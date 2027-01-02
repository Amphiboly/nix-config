# hosts/datum/default.nix
#
# datum: HP Spectre x360 15-ch, i7-8550U, 16 GB, Intel UHD 620 + NVIDIA
# MX150 (unused), since 2026-10-12. The testing machine: changes go here
# first, deployed from nostrum (~/Projects/manage/nix-config-merge-plan.md).
# Joined this repo from datum-config (2a142a3) on 2026-12-21.
#
# What every host has is in ../common.nix. This file adds only what is
# datum's own: its hardware and disk files, its secrets, the feature
# modules only it has, and its local.* settings.
_: {
  imports = [
    ../common.nix

    # Hardware & Platform
    ./hardware-configuration.nix
    ./laptop-configuration.nix
    ../../modules/nixos/dgpu-mx150.nix # MX150: nouveau off, powered down

    # Disk layout (disko)
    ./disko-config.nix

    # datum's own secrets (syncthing identity, password hashes, builder key)
    ./secrets.nix

    # Login by face (Gaze, the built-in IR camera).
    ../../modules/nixos/facial-auth.nix

    # Desktop: Pollen, compositor to login screen (per-user: home.nix).
    ../../modules/nixos/desktop/pollen.nix

    # Offloads builds to nostrum (build-host.nix there).
    ../../modules/nixos/remote-builder.nix

    # Deployed from nostrum: its root may log in here with one key
    # (deploy-host.nix there).
    ../../modules/nixos/deploy-target.nix
  ];

  networking.hostName = "datum";

  # Boot menu text: of the firmware's four modes, 3 reads best (2 is
  # fine too); chosen with `r` at the menu, 2026-12-23. Set in
  # lanzaboote's loader.conf directly: systemd-boot.consoleMode's enum
  # has no "3" (boot.nix).
  boot.lanzaboote.settings.console-mode = "3";

  # No working copy of the repo here: datum is deployed from nostrum. nh,
  # nixd and mksecrets leave themselves out.
  local.repo = null;

  # rik's datum-only Home Manager settings: displays, Syncthing peers.
  home-manager.users.rik.imports = [./home.nix];

  # datum doesn't prune the shared backup repo (nostrum does, since
  # 2026-12-10): local.backups.prune stays at its default, false.
}
