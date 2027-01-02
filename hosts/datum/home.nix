# hosts/datum/home.nix
#
# rik's Home Manager settings that are datum's own: its displays and its
# Syncthing peers. Imported for rik by hosts/datum/default.nix, on top of
# ../../home.nix (via ../common.nix).
_: {
  # The desktop, Pollen's per-user half (nostrum has Noctalia instead).
  imports = [../../home/modules/desktop-integration/pollen.nix];

  # Outputs: the seed for ~/.config/umbriel/outputs.toml, written only
  # when that file is missing. Pollen's Settings keeps its own display
  # changes elsewhere, and they win over this file (umbriel-outputs.nix).
  local.umbriel.outputs = {
    # 3840x2160 panel, 34 cm wide.
    eDP-1 = {
      scale = 1.75;
      position = [0 0];
    };
    # The LG ultrawide, by its config name (`umbriel outputs`), since
    # its connector moves between DP-1 and DP-2. Pinned to the right of
    # the panel (3840 / 1.75 = 2194 logical px): a disable/enable cycle
    # (umbriel-outputs-reset, Mod+Shift+O) otherwise re-places it at
    # 0,0 on top of eDP-1.
    "LG Electronics LG ULTRAWIDE 0x00022572".position = [2194 0];
  };

  # Syncthing (syncthing.nix): ~/Projects and ~/Documents with nostrum.
  local.syncthing.peers = ["nostrum"];
}
