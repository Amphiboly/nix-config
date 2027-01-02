# home/modules/desktop-integration/pollen.nix
#
# Pollen's per-user half (modules/nixos/desktop/pollen.nix has the rest and
# what it is): a starting point for the shell, carried over from Noctalia
# where a setting means the same. Bars, widgets and the like start at
# Pollen's defaults; its bar layout isn't Noctalia's.
#
# This is ~/.config/pollen/config.toml, read-only. Changes made in Settings
# go to ~/.local/state/pollen/pollen.toml and win over it, so a value
# changed there no longer follows this file until it's reset there.
# Settings' display, keyboard shortcut and window changes go the same way
# to ~/.local/state/pollen/umbriel.toml, over umbriel.nix. To check:
#   pollen-desktop config validate
#   pollen-desktop config export     (the two merged, with defaults)
#
# Colours elsewhere: kitty from the template below, Luciole, the calculator
# and Qt from Pollen's built-in ones. The rest of what Noctalia themed comes
# from community templates, which Pollen downloads: add them in Settings ->
# Look & Feel -> App theming. Until then helix, fzf and Zen keep the last
# palette Noctalia rendered on this machine, and starship its fallback.
{
  config,
  pkgs,
  ...
}: let
  toml = pkgs.formats.toml {};
  wallpapers = "${config.home.homeDirectory}/Pictures/wallpapers";

  # Terminal colours under the names Pollen gives them in templates.
  kittyTheme = let
    color = name: "{{ colors.terminal_${name}.default.hex }}";
    ansi = ["black" "red" "green" "yellow" "blue" "magenta" "cyan" "white"];
    block = offset: group:
      builtins.genList (i: "color${toString (i + offset)} ${color "${group}_${builtins.elemAt ansi i}"}") 8;
  in
    pkgs.writeText "kitty-pollen.in" (builtins.concatStringsSep "\n" ([
        "foreground ${color "foreground"}"
        "background ${color "background"}"
        "cursor ${color "cursor"}"
        "cursor_text_color ${color "cursor_text"}"
        "selection_foreground ${color "selection_fg"}"
        "selection_background ${color "selection_bg"}"
      ]
      ++ block 0 "normal"
      ++ block 8 "bright")
    + "\n");
in {
  local.shell = {
    name = "pollen";
    templates.kitty = {
      input_path = "${kittyTheme}";
      output_path = "${config.xdg.configHome}/kitty/themes/pollen.conf";
      # kitty rereads its config on SIGUSR1.
      reload = {
        process = "kitty";
        signal = "SIGUSR1";
      };
    };
  };

  xdg.configFile."pollen/config.toml".source = toml.generate "pollen-config.toml" {
    shell.font = {
      family = config.theme.font.gui;
      monospace = config.theme.font.mono;
    };

    theme = {
      mode = "light";
      shell_mode = "dark";
      source = "wallpaper";
      wallpaper_scheme = "m3-tonal-spot";
      qt_color_scheme = "pollen-theme"; # the qt template's
      templates = {
        builtin_ids = ["calculator" "luciole" "qt"];
        user = config.local.shell.templates;
      };
    };

    wallpaper = {
      directory = wallpapers;
      fill_mode = "stretch";
      default.path = "${wallpapers}/abstract-dark.png";
    };

    # Off by default in Pollen. Screen off after 10 minutes, lock after 15.
    idle = {
      behavior_order = ["screen-off" "lock" "lock-and-suspend"];
      pre_action_fade_seconds = 10;
      behavior = {
        screen-off = {
          action = "screen_off";
          enabled = true;
          timeout = 600;
          resume_command = "umbriel-outputs-reset"; # umbriel.nix
        };
        lock = {
          action = "lock";
          enabled = true;
          timeout = 900;
        };
      };
    };
  };
}
