# home/modules/desktop-integration/umbriel-outputs.nix
#
# Display layout, owned at runtime by the Umbriel Displays plugin
# (prponkshe/umbriel-displays, enabled in assets/rik/noctalia.toml), since
# 2026-12-26. Its panels set resolution, refresh, scale, rotation and
# arrangement, and write them to ~/.config/umbriel/outputs.toml, which
# config.toml includes. Every change is checked with `umbriel config
# validate` before it lands, and is persistent as written: no save step.
#
# Listing a plugin in the asset's [plugins].enabled doesn't fetch it: the
# first time on each machine, run
#   noctalia msg plugins enable prponkshe/umbriel-displays
# (until then Noctalia logs "unrecognized widget type" for its bar widget).
# The install lives in ~/.local/state/noctalia/plugins, under /home, so
# it survives reboots.
#
# So outputs are no longer declared in Nix: an [output.*] section in
# config.toml would override the include and silently win over the
# plugin. Each host's local.umbriel.outputs (hosts/<name>/home.nix) only
# seeds the file: it is written, as an ordinary writable file, when there
# is none. To go back to the seed, delete the file and rebuild (or log
# out and in; Home Manager activation runs at the switch).
#
# The plugin keys sections by make, model and serial ("<make> <model>
# <serial>", Unknown for a blank field), so the LG keeps its settings when
# its connector moves between DP-1 and DP-2. Its watchdog service turns a
# display back on if none is enabled, and repacks overlapping ones; both
# repairs are written to the file too.
#
# On datum (Pollen, since 2027-01-01) the plugin is gone. outputs.toml
# stays as the base layout, and display changes made in Pollen's Settings
# go to ~/.local/state/pollen/umbriel.toml, which wins over it.
{
  config,
  lib,
  pkgs,
  ...
}: let
  toml = pkgs.formats.toml {};
  seed = toml.generate "umbriel-outputs-seed.toml" {output = config.local.umbriel.outputs;};
  target = "${config.xdg.configHome}/umbriel/outputs.toml";
in {
  options.local.umbriel.outputs = lib.mkOption {
    inherit (toml) type;
    default = {};
    example = {"eDP-1".scale = 1.5;};
    description = ''
      [output.*] sections that seed ~/.config/umbriel/outputs.toml when it
      doesn't exist. After that the Umbriel Displays plugin owns the file.
    '';
  };

  config = {
    # Relative to ~/.config/umbriel, like noctalia.toml (umbriel.nix);
    # optional, so a missing file is no error.
    programs.umbriel.settings.include.optional.files = ["outputs.toml"];

    home.activation.umbrielOutputsSeed = lib.hm.dag.entryAfter ["writeBoundary"] ''
      if [ ! -e ${lib.escapeShellArg target} ]; then
        run install -D -m 0644 ${seed} ${lib.escapeShellArg target}
      fi
    '';
  };
}
