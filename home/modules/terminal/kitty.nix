# home/modules/terminal/kitty.nix
#
# rik's kitty settings live in assets/rik/kitty.conf: kitty's full commented
# default config with rik's changes uncommented, kept whole so it can be
# diffed against a new release's defaults. It is pulled in with kitty's
# `include` rather than replacing kitty.conf, so Home Manager's generated
# parts (font from the theme module, shell integration) still apply. The
# include comes last, so settings in the file win.
#
# Colours come from Noctalia: its built-in kitty template renders
# ~/.config/kitty/themes/noctalia.conf from the shell's palette (it follows
# Noctalia's light/dark `mode`), and the first include below loads it.
# Noctalia's own hook would add that include itself, but kitty.conf is a
# read-only store link, so it fails ("cannot touch kitty.conf") and the
# include lives here instead. Same failure means Noctalia can't signal
# running kittys: palette changes show up in new windows, or after
# ctrl+shift+f5 (reload config) in existing ones. No autoThemeFiles: kitty
# would switch to them on the OS light/dark change, over Noctalia's colours.
#
# With Pollen (datum) it works the same way, with pollen in the file names;
# the colour template is ours there (desktop-integration/pollen.nix).
#
# To try a setting before editing the asset (kitty.conf is a read-only store
# link): `kitty -o key=value`, or `kitty -c ~/.config/kitty/kitty.conf -c
# /path/to/trial.conf` for a batch of them.
#
# SSH sessions get a white background, so a remote shell can't be mistaken
# for a local one (Noctalia's wallpaper-derived palette is never white).
# The `ssh` alias (zsh.nix) runs `kitty +kitten ssh`, which reads
# ssh.conf; its `color_scheme` applies ssh-light.conf for the length of the
# session and restores the window's colours afterwards. Settings before any
# `hostname` line apply to every host. `command ssh` bypasses the kitten,
# and with it the colours. Only text, cursor and selection colours in the
# scheme file are used. The palette is GitHub Light, chosen so all sixteen
# colours stay readable on white.
#
# Background opacity follows Noctalia's light/dark mode (2026-12-26):
# 0.85 suits light palettes, 0.4 dark ones, and kitty has only one
# background_opacity. A Noctalia user template picks one of two one-line
# files by mode and renders it to themes/noctalia-opacity.conf, included
# last so it beats the asset's 0.95 (still the fallback before Noctalia's
# first render). New windows read it at startup; its hook pushes the value
# to running kittys over remote control (allow_remote_control socket-only,
# listen_on unix:@kitty-{kitty_pid}, dynamic_background_opacity, all in
# the asset). ctrl+shift+a then m/l nudges a window; then d resets it.
{
  config,
  pkgs,
  ...
}: let
  shell = config.local.shell.name;
  opacity = {
    light = "0.85";
    dark = "0.4";
  };
  opacityFile = mode: pkgs.writeText "kitty-opacity-${mode}.conf" "background_opacity ${opacity.${mode}}\n";
  opacityOutput = "${config.xdg.configHome}/kitty/themes/${shell}-opacity.conf";
  # Every kitty listens on @kitty-<pid> (abstract socket). kitty +kitten
  # processes have none, so sockets, not process names, find the targets.
  pushOpacity = pkgs.writeShellScript "kitty-push-opacity" ''
    set -u
    value=$(${pkgs.gawk}/bin/awk '$1 == "background_opacity" { print $2 }' ${opacityOutput})
    [ -n "$value" ] || exit 0
    for sock in $(${pkgs.iproute2}/bin/ss -xlH | ${pkgs.gnugrep}/bin/grep -o '@kitty-[0-9]*' | sort -u); do
      ${pkgs.coreutils}/bin/timeout 3 ${pkgs.kitty}/bin/kitten @ --to "unix:$sock" \
        set-background-opacity --all "$value" || true
    done
  '';
in {
  home.sessionVariables.TERMINAL = "kitty";

  local.shell.templates.kitty_opacity = {
    input_path = "${opacityFile "light"}";
    input_path_modes = {
      light = "${opacityFile "light"}";
      dark = "${opacityFile "dark"}";
    };
    output_path = opacityOutput;
    post_hook = "${pushOpacity}";
  };

  programs.kitty = {
    enable = true;
    font = {
      name = config.theme.font.mono;
      size = config.theme.font.monoSize;
    };
    settings = {
      scrollback_lines = 10000;
      close_on_child_death = "yes";
      update_check_interval = 0; # Disables redundant background update checks
      background_opacity = "0.95";
      "wayland_enable_ime" = "no";
    };
    extraConfig = ''
      include themes/${shell}.conf
      include ${../../../assets/rik/kitty.conf}
      include themes/${shell}-opacity.conf
    '';
  };

  xdg.configFile = {
    "kitty/ssh.conf".text = ''
      color_scheme ssh-light.conf
    '';

    "kitty/ssh-light.conf".text = ''
      foreground #24292f
      background #ffffff
      cursor #0969da
      cursor_text_color #ffffff
      selection_foreground #24292f
      selection_background #b6e3ff
      color0 #24292f
      color8 #57606a
      color1 #cf222e
      color9 #a40e26
      color2 #116329
      color10 #1a7f37
      color3 #4d2d00
      color11 #633c01
      color4 #0969da
      color12 #218bff
      color5 #8250df
      color13 #a475f9
      color6 #1b7c83
      color14 #3192aa
      color7 #6e7781
      color15 #8c959f
    '';
  };
}
