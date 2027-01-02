# hosts/nostrum/home.nix
#
# rik's Home Manager settings that are nostrum's own: its displays, its
# Syncthing peers, its Windows guest. Imported for rik by
# hosts/nostrum/default.nix, on top of ../../home.nix (via ../common.nix).
_: {
  imports = [
    # The desktop shell (datum has Pollen instead).
    ../../home/modules/desktop-integration/noctalia.nix
    # RDP profile and launcher for the Windows 11 guest on this machine.
    ../../home/modules/desktop-integration/rdp-nostrum11.nix
    # Claude Code skill for the ConTeXt reference corpus kept in
    # ~/.local/share/context-corpus on this machine.
    ../../home/modules/productivity/context-corpus.nix
  ];

  # Outputs: the seed for ~/.config/umbriel/outputs.toml, written only
  # when that file is missing; the Umbriel Displays plugin owns it after
  # that (umbriel-outputs.nix).
  local.umbriel.outputs = {
    # nostrum's 2880x1800 panel is as wide as datum's 3840x2160 (34 cm),
    # with three quarters of its pixels across: 4/3 here matches datum's
    # 1.75 in physical size (1.75 * 2880 / 3840 = 1.31) and gives a whole
    # 2160x1350 logical. 1.75 came over from datum-config (2026-12-10).
    eDP-1 = {
      scale = 4.0 / 3;
      position = [0 0];
    };
    # The LG ultrawide, by its config name (`umbriel outputs`), since
    # its connector moves between DP-1 and DP-2. Pinned to the right of
    # the panel (2880 / (4/3) = 2160 logical px): a disable/enable cycle
    # (umbriel-outputs-reset, Mod+Shift+O) otherwise re-places it at
    # 0,0 on top of eDP-1.
    "LG Electronics LG ULTRAWIDE 0x00022572".position = [2160 0];
  };

  # The panel is OLED: true black switches pixels off. (An LCD gains
  # nothing from it.)
  programs.noctalia.settings.theme.pure_black_dark = true;

  # Syncthing (syncthing.nix): ~/Projects and ~/Documents with datum.
  local.syncthing.peers = ["datum"];
}
