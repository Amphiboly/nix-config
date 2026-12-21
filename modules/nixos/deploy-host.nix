# modules/nixos/deploy-host.nix
#
# Deploys datum from here (merge plan, phase 4; datum has no repo of its
# own). datum's side is deploy-target.nix: its root accepts one key, from
# this host's tailnet addresses only.
#
#   deploy-datum [boot|switch|test|dry-activate]     (default: boot)
#
# Two steps, so that only the second needs root:
#   1. As rik: build datum's system from local.repo, like any build here
#      (rik's git checkout, rik's eval; root would trip git's ownership
#      check on the repo).
#   2. Through sudo, deploy-datum-activate: root copies that closure to
#      datum (`nix copy --no-check-sigs`, over ssh-ng; datum's daemon
#      trusts its root, so it accepts the unsigned paths), sets datum's system profile (boot and
#      switch), and runs switch-to-configuration there under systemd-run,
#      as nixos-rebuild does, so a dropped SSH connection can't cut an
#      activation short.
# A boot or switch is also recorded here, in the profile
# /nix/var/nix/profiles/deployed/datum: it keeps the deployed system from
# nostrum's garbage collection, and the nightly compares against it.
# The nightly (nightly-upgrade.nix) stages datum with the same activator,
# registered under local.deployTargets.
# `boot` is the default on purpose: the session-killing risk is why the
# nightly only stages boots too. Reboot datum to pick it up.
#
# The key is a root-only sops secret (datum-deploy-ssh-key, in
# secrets/nostrum.yaml via hosts/nostrum/secrets.nix). Root's ssh uses it
# for datum only (the Match block below); rik's own SSH to datum is
# unaffected (1Password agent, as before).
{
  config,
  pkgs,
  ...
}: let
  target = "datum.taildad098.ts.net";

  activate = pkgs.writeShellApplication {
    name = "deploy-datum-activate";
    runtimeInputs = [config.nix.package pkgs.openssh];
    text = ''
      action=''${1:?usage: deploy-datum-activate ACTION /nix/store/...-nixos-system-datum-...}
      out=''${2:?missing system path}
      die() { echo "deploy-datum-activate: $*" >&2; exit 1; }

      [ "$(id -u)" -eq 0 ] || die "run as root (deploy-datum does that through sudo)"
      case $action in
        boot | switch | test | dry-activate) ;;
        *) die "unknown action $action" ;;
      esac
      # Only a datum system closure, and only from the store.
      [[ $out =~ ^/nix/store/[a-z0-9]{32}-nixos-system-datum-[^/]+$ ]] || die "not a datum system: $out"
      [ -x "$out/bin/switch-to-configuration" ] || die "no switch-to-configuration in $out"

      echo "Copying $out to ${target}..."
      # --no-check-sigs: these paths were built here and carry no
      # signature. datum's daemon honours it only because the client is
      # its root (trusted-users); without it nix copy asks for signatures.
      nix copy --no-check-sigs --to "ssh-ng://root@${target}" "$out"

      if [ "$action" = boot ] || [ "$action" = switch ]; then
        ssh "root@${target}" nix-env -p /nix/var/nix/profiles/system --set "$out"
        mkdir -p /nix/var/nix/profiles/deployed
        nix-env -p /nix/var/nix/profiles/deployed/datum --set "$out"
      fi

      echo "Running switch-to-configuration $action on datum..."
      ssh "root@${target}" systemd-run \
        -E LOCALE_ARCHIVE -E NIXOS_INSTALL_BOOTLOADER \
        --collect --no-ask-password --pipe --quiet --wait \
        --service-type=exec --unit=nixos-rebuild-switch-to-configuration \
        "$out/bin/switch-to-configuration" "$action"
      echo "Done ($action)."
    '';
  };

  deploy = pkgs.writeShellApplication {
    name = "deploy-datum";
    runtimeInputs = [config.nix.package];
    text = ''
      action=''${1:-boot}
      case $action in
        boot | switch | test | dry-activate) ;;
        *)
          echo "usage: deploy-datum [boot|switch|test|dry-activate]" >&2
          exit 2
          ;;
      esac
      echo "Building datum's system from ${config.local.repo}..."
      out=$(nix build --no-link --print-out-paths \
        "${config.local.repo}#nixosConfigurations.datum.config.system.build.toplevel")
      echo "Built $out"
      exec sudo ${activate}/bin/deploy-datum-activate "$action" "$out"
    '';
  };
in {
  environment.systemPackages = [deploy];
  local.deployTargets.datum = "${activate}/bin/deploy-datum-activate";

  programs.ssh = {
    # datum's host key, pinned (as remote-builder.nix pins nostrum's there).
    knownHosts.datum = {
      hostNames = [target "datum" "100.68.214.105" "fd7a:115c:a1e0::8232:d66a"];
      publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKmt5o8ikD2rWVtVW/sOzWAe7r3Hmg0oN1KKGdboHsQl";
    };
    # Root only: the deploy key, as datum's root, no agent, no prompts.
    # `Match all` closes the block: ssh_config has no end marker, and
    # whatever NixOS puts after extraConfig (libvirt's Include, first)
    # would otherwise apply to root-to-datum only.
    extraConfig = ''
      Match localuser root host ${target}
        User root
        IdentityFile ${config.sops.secrets."datum-deploy-ssh-key".path}
        IdentitiesOnly yes
        IdentityAgent none
        BatchMode yes
        ConnectTimeout 10
      Match all
    '';
  };
}
