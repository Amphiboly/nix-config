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
    backups.prune = lib.mkEnableOption ''
      the weekly prune of the shared rustic repository (backups.nix, section
      3b). Exactly one host should set it'';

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
