# modules/nixos/local.nix
#
# Options that more than one module reads, under the neutral `local.*`
# prefix (2026-12-21, ahead of datum joining this repo;
# ~/Projects/manage/nix-config-merge-plan.md). A host says what it has
# once, in hosts/<name>/, and the modules that care read it. Modules never
# test networking.hostName.
#
# local.impermanence is declared in impermanence.nix, the one module that
# reads it. local.backups.prune is read only by backups.nix too, but that
# file has no `config =` wrapper to hang an option beside, so it's here.
{lib, ...}: {
  options.local = {
    repo = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "/home/rik/Projects/nostrum/nostrum-config";
      description = ''
        Absolute path of this flake's working copy, on the machine that
        manages it (nostrum); null on a host without one (datum, deployed
        from nostrum). Read by nh (nix-settings.nix), the nightly update,
        and through osConfig by the Home Manager modules that point tools
        at the repo (nixd in vim and helix, Claude Code's read permission,
        Noctalia's nix widgets, mksecrets in home.nix). With null, each of
        those leaves itself out.
      '';
    };

    backups.prune = lib.mkEnableOption ''
      the weekly prune of the shared rustic repository (backups.nix, section
      3b). Exactly one host should set it'';

    deployTargets = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = {};
      example = lib.literalExpression ''{datum = "''${activate}/bin/deploy-datum-activate";}'';
      description = ''
        Other hosts this one deploys, by nixosConfigurations name: each
        maps to a root-run command taking ACTION and a built system path
        (deploy-host.nix registers datum's). The nightly update builds
        and stages each of them alongside this host.
      '';
    };

    stateDirectories = lib.mkOption {
      type = lib.types.listOf (lib.types.submodule {
        options = {
          directory = lib.mkOption {
            type = lib.types.str;
            description = "Absolute path of the directory.";
          };
          mode = lib.mkOption {
            type = lib.types.str;
            default = "0755";
            description = "Mode for the preserved directory.";
          };
        };
      });
      default = [];
      example = [
        {
          directory = "/var/lib/fprint";
          mode = "0700";
        }
      ];
      description = ''
        Machine state a feature module adds to the common set, for a
        feature only some hosts have (fingerprint.nix: fprintd's index).
        impermanence.nix preserves each one across the root wipe, and
        backups.nix backs it up with the rest of the system state.
      '';
    };
  };
}
