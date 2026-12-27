# hosts/common.nix
#
# What every host in this repo has: imported by hosts/<name>/default.nix,
# which adds only what is that machine's own (its hardware and disk files,
# its secrets, the feature modules only it has) and sets its local.*
# options. Split out of hosts/nostrum/default.nix on 2026-12-21, ahead of
# datum joining this repo (~/Projects/manage/nix-config-merge-plan.md).
#
# A module belongs here when every host imports it. One that only some
# hosts have (fingerprint.nix, a GPU module, the build host or client)
# goes in those hosts' files instead.
{
  inputs,
  config,
  ...
}: {
  imports = [
    # Hardware & Platform: both hosts are Intel laptops on SSDs.
    inputs.nixos-hardware.nixosModules.common-cpu-intel
    inputs.nixos-hardware.nixosModules.common-pc-laptop
    inputs.nixos-hardware.nixosModules.common-pc-ssd

    # Disko (each host's layout: hosts/<name>/disko-config.nix)
    inputs.disko.nixosModules.disko

    # Sops Secrets (shared ones: modules/nixos/secrets.nix; each host's own:
    # hosts/<name>/secrets.nix)
    inputs.sops-nix.nixosModules.sops

    # Secure Boot: lanzaboote replaces systemd-boot (see secure-boot.nix)
    inputs.lanzaboote.nixosModules.lanzaboote

    # Impermanence: state preserved from /persist (impermanence.nix,
    # IMPERMANENCE-PLAN.md)
    inputs.preservation.nixosModules.default
    ../modules/nixos/impermanence.nix

    # Options shared between modules (local.*)
    ../modules/nixos/local.nix

    # Core system modules
    ../modules/nixos/secrets.nix
    ../modules/nixos/sudo.nix
    ../modules/nixos/journald.nix
    ../modules/nixos/sysrq.nix
    ../modules/nixos/lockup-detection.nix
    ../modules/nixos/boot.nix
    ../modules/nixos/secure-boot.nix
    ../modules/nixos/firmware.nix
    ../modules/nixos/tpm2.nix
    ../modules/nixos/networking.nix
    ../modules/nixos/tailscale-routes.nix
    ../modules/nixos/bluetooth.nix
    ../modules/nixos/backups.nix
    ../modules/nixos/ntfy-alerts.nix
    ../modules/nixos/alert-sandbox.nix
    ../modules/nixos/filesystems.nix
    ../modules/nixos/printing.nix
    ../modules/nixos/fonts.nix
    ../modules/nixos/nix-settings.nix
    ../modules/nixos/power-management.nix
    ../modules/nixos/pipewire.nix
    ../modules/nixos/session-daemons.nix
    ../modules/nixos/ssh.nix
    ../modules/nixos/onepassword.nix
    ../modules/nixos/kdeconnect.nix
    ../modules/nixos/remote-desktop.nix
    # libvirt/QEMU for Windows 11 guests (nostrum's real one, Quicken, Word,
    # Excel; datum's test one)
    ../modules/nixos/virtualisation.nix
    ../modules/nixos/dropbox-sync.nix
    ../modules/nixos/system-environment.nix
    ../modules/nixos/fastfetch.nix
    ../modules/nixos/monitoring.nix
    # Loader shim for generic-Linux binaries (Claude Desktop's Code tab)
    ../modules/nixos/nix-ld.nix

    # Users
    ../modules/nixos/users/default.nix
    ../modules/nixos/users/root.nix
    ../modules/nixos/users/rik.nix

    # Desktop: Umbriel (compositor) + Noctalia (shell, per-user in Home
    # Manager) is the only session, behind noctalia-greeter. COSMIC and
    # cosmic-greeter were the desktop and login screen until 2026-11-03
    # (tag last-cosmic).
    ../modules/nixos/desktop/noctalia-greeter.nix
    ../modules/nixos/desktop/umbriel.nix
    ../modules/nixos/desktop/shared-services.nix
    # File manager: Luciole (Noctalia's) since 2026-11-16. Strata was on
    # trial 2026-11-14..16 (git history); thunar.nix before that.
    ../modules/nixos/desktop/luciole.nix

    # Home Manager: system-managed activation, rik only (the standalone
    # homeConfigurations went with the guest account, 2026-12-21).
    inputs.home-manager.nixosModules.home-manager
  ];

  # IMPERMANENCE-PLAN.md: state preserved from /persist (stage 2, since
  # 2026-11-09), and / wiped at every boot (stage 3, since 2026-11-11).
  # Setting wipe to false stops the wiping and keeps the preservation.
  local.impermanence = {
    enable = true;
    wipe = true;
  };

  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [
    inputs.nur.overlays.default
    # Noctalia's and Umbriel's overlays are deliberately NOT applied here --
    # they would build `pkgs.noctalia`/`pkgs.umbriel` against this overlay
    # stack (NUR etc.), which no binary cache matches. Both packages come
    # straight from the flakes instead (noctalia.nix, umbriel.nix).
  ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "hm-backup";
    extraSpecialArgs = {inherit inputs;};
    sharedModules = [
      inputs.sops-nix.homeManagerModules.sops
      {systemd.user.startServices = "sd-switch";}
    ];
    users.rik = {
      imports = [../home.nix];
      # Syncthing's device identity, per host: the secrets are named after
      # the host (syncthing-<host>-cert/-key, in hosts/<name>/secrets.nix).
      # HM's syncthing unit copies both files into ~/.local/state/syncthing
      # at every start (ExecStartPre).
      services.syncthing = let
        host = config.networking.hostName;
      in {
        cert = config.sops.secrets."syncthing-${host}-cert".path;
        key = config.sops.secrets."syncthing-${host}-key".path;
      };
    };
  };
}
