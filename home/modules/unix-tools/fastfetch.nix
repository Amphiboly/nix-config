# home/modules/unix-tools/fastfetch.nix
#
# rik's fastfetch config, written by Home Manager to
# ~/.config/fastfetch/config.jsonc. fastfetch reads that ahead of the
# system-wide /etc/fastfetch/config.jsonc (modules/nixos/fastfetch.nix),
# which stays as the default for other users. zsh.nix runs it at every
# interactive shell start, adding the NixOS logo on the command line.
#
# It's a Home Manager module so it can read Home Manager values at build
# time instead of running commands at every shell start:
# - the GUI and terminal fonts from theme.font (theme/fonts.nix). On
#   Umbriel fastfetch's own font module finds nothing (it reads GTK/Qt/DE
#   font settings, and there are none), and terminalfont only works from
#   inside the terminal it describes.
# - the shell's version (Noctalia or Pollen) from its package. Noctalia
#   isn't a desktop environment fastfetch recognises ("No DE found").
# What fastfetch can detect itself (WM, login manager, terminal and editor
# versions) it still does, with `format` adding the rest. A font picked at
# runtime in Noctalia's own Settings is not shown; this shows theme.font.gui.
#
# Key icons are Nerd Font glyphs, written as JSON escapes (decoded by
# `nf`) so the codepoints stay readable here. The kitty font is a Nerd Font.
{
  config,
  inputs,
  pkgs,
  ...
}: let
  desktop =
    {
      noctalia = {
        name = "Noctalia ${config.programs.noctalia.package.version}";
        greeter = "Noctalia Greeter";
      };
      pollen = {
        name = "Pollen ${inputs.pollen.packages.${pkgs.stdenv.hostPlatform.system}.pollen-desktop.version}";
        greeter = "Pollen Greeter";
      };
    }
    .${
      config.local.shell.name
    };
  inherit (config.theme) font;
  nf = escape: builtins.fromJSON ''"${escape}"'';

  # fastfetch's editor module shows one editor: $VISUAL if set, else
  # $EDITOR. While only EDITOR is set (vim-rik.nix), that's enough. Once
  # home.sessionVariables.VISUAL names a different editor, the line runs
  # the module twice instead, once with VISUAL cleared so it falls back to
  # EDITOR, and shows both. (A VISUAL set outside Home Manager isn't seen
  # here; the plain module would then show only the visual editor.)
  vars = config.home.sessionVariables;
  hasVisual = vars ? VISUAL && vars.VISUAL != (vars.EDITOR or null);
  editorIcon = nf "\\udb85\\udf8e";
  editorLine =
    if hasVisual
    then {
      type = "command";
      key = "Editor";
      keyIcon = editorIcon;
      text = ''
        q='.[0].result | [.name, .version] | map(select(. != "")) | join(" ")'
        v=$(fastfetch --format json -s editor | jq -r "$q")
        e=$(VISUAL= fastfetch --format json -s editor | jq -r "$q")
        echo "$v (visual), $e (text)"
      '';
    }
    else {
      type = "editor";
      key = "Editor";
      keyIcon = editorIcon;
      format = "{name} {version}";
    };

  # The system generations, read at every run (they change without a Home
  # Manager rebuild): the one booted, the one running, and the profile's
  # default, which the next boot loads. A generation's number is that of
  # the system-N-link pointing at its store path (the highest N if several
  # do). When all three agree the line is just the number; otherwise it
  # names each, e.g. after switches since the last reboot, or a `boot`
  # deploy or the nightly. A booted generation whose link a clean has
  # since removed shows as "deleted" (the system itself stays, held by
  # /run/booted-system); a running system with no link, as after a `test`
  # activation, as "none". One find and one awk, since this runs at every
  # shell start.
  generationLine = {
    type = "command";
    key = "Generation";
    keyIcon = nf "\\udb80\\udeda"; # nf-md-history
    text = ''
      p=/nix/var/nix/profiles
      find "$p" -maxdepth 1 -name 'system-*-link' -printf '%f %l\n' |
        awk -v b="$(readlink -f /run/booted-system)" \
          -v r="$(readlink -f /run/current-system)" \
          -v nx="$(readlink "$p/system")" '
          function num(s) { sub(/^system-/, "", s); sub(/-link$/, "", s); return s + 0 }
          { n = num($1); if ($2 == b && n > B) B = n; if ($2 == r && n > R) R = n }
          END {
            N = num(nx); if (!B) B = "deleted"; if (!R) R = "none"
            if (B == R && R == N) print R
            else printf "Booted: %s, Running: %s, Next boot: %s\n", B, R, N
          }'
    '';
  };
in {
  programs.fastfetch = {
    enable = true;
    settings = {
      "$schema" = "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json";
      logo.padding = {
        left = 1;
        top = 6;
      };
      display = {
        key = {
          type = "both";
          width = 14;
        };
        separator = " ";
      };
      modules = [
        "title"
        "separator"
        "os"
        "kernel"
        "packages"
        generationLine
        {
          type = "custom";
          key = "DE";
          keyIcon = nf "\\udb81\\udd94"; # nf-md-weather_night
          format = desktop.name;
        }
        {
          type = "lm";
          key = "LM";
          format = "${desktop.greeter} ({service})";
        }
        {
          type = "wm";
          key = "WM";
          keyIcon = nf "\\uf488";
          format = "{pretty-name} {protocol-name} – ${font.gui}";
        }
        "shell"
        {
          type = "terminal";
          key = "Terminal";
          keyIcon = nf "\\ue795";
          format = "{pretty-name} {version} – ${font.mono} (${toString font.monoSize}pt)";
        }
        editorLine
        "separator"
        "host"
        "cpu"
        "gpu"
        "memory"
        "disk"
        "swap"
        "uptime"
        "separator"
        {
          type = "colors";
          symbol = "circle";
        }
      ];
    };
  };
}
