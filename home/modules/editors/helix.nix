# home/modules/editors/helix.nix
#
# LSP/formatter wiring for nix/typst/markdown and TeX (ConTeXt, LaTeX,
# BibTeX via digestif), plus theme, editor appearance and keybindings.
# Vim stays the default editor ($EDITOR, vim-rik.nix); helix is there to be
# run as `hx`.
#
# Servers are referenced by absolute store path, so nothing has to be on
# PATH.
#
# The theme is Noctalia's: its built-in helix template (listed in
# assets/rik/noctalia.toml) renders ~/.config/helix/themes/noctalia.toml
# from the shell palette. Its post hook (5.5) sends SIGUSR1 to running hx
# processes, which makes them reload config, so open editors follow palette
# changes. Until Noctalia first renders the file, helix falls back to its
# default theme with a warning.
{
  lib,
  osConfig,
  pkgs,
  ...
}: let
  flake = ''(builtins.getFlake "${osConfig.local.repo}")'';
  os = "${flake}.nixosConfigurations.${osConfig.networking.hostName}";
in {
  programs.helix = {
    enable = true;
    languages = {
      language = [
        {
          name = "nix";
          auto-format = true;
          language-servers = ["nixd"];
          formatter.command = lib.getExe pkgs.alejandra;
        }
        {
          name = "typst";
          auto-format = true;
          language-servers = ["tinymist"];
        }
        {
          name = "markdown";
          auto-format = true;
          language-servers = ["marksman"];
          formatter = {
            command = lib.getExe pkgs.prettier;
            args = ["--parser" "markdown"];
          };
        }
        # ConTeXt: Helix has no language for it, so .mkiv/.mkvi/.mkxl/.mklx
        # had none at all. Highlighting borrows the LaTeX grammar (queries
        # inherited below); digestif is the server, as in vim.nix, and is
        # told it's ConTeXt by the language name. .tex stays LaTeX here
        # (vim instead defaults it to ConTeXt via g:tex_flavor).
        {
          name = "context";
          scope = "source.context";
          file-types = ["mkiv" "mkvi" "mkxl" "mklx" "mkii"];
          comment-token = "%";
          grammar = "latex";
          language-servers = ["digestif"];
        }
        # digestif instead of the default texlab, which isn't installed.
        {
          name = "latex";
          language-servers = ["digestif"];
        }
        {
          name = "bibtex";
          language-servers = ["digestif"];
        }
      ];

      language-server = {
        nixd = {
          command = lib.getExe pkgs.nixd;
          args = ["--semantic-tokens=true"];
          # Same expressions as vim's nixd settings (vim.nix): nixpkgs,
          # NixOS and Home Manager option completion from this repo. Left
          # out on a host without the repo (local.repo null): nixd runs on
          # its defaults there.
          config.nixd = lib.mkIf (osConfig.local.repo != null) {
            nixpkgs.expr = "import ${flake}.inputs.nixpkgs { }";
            options = {
              nixos.expr = "${os}.options";
              home-manager.expr = "${os}.options.home-manager.users.type.getSubOptions [ ]";
            };
          };
        };
        tinymist.command = lib.getExe pkgs.tinymist;
        marksman = {
          command = lib.getExe pkgs.marksman;
          args = ["server"];
        };
        digestif.command = "${pkgs.lua54Packages.digestif}/bin/digestif";
      };
    };

    settings = {
      theme = "noctalia";

      editor = {
        line-number = "relative";
        cursorline = true;
        bufferline = "multiple";

        cursor-shape = {
          normal = "block";
          insert = "bar";
          select = "underline";
        };

        search.smart-case = false;

        indent-guides = {
          render = true;
          character = "┋";
          skip-levels = 1;
        };

        whitespace.characters = {
          space = " ";
          tab = "→";
          newline = "⏎";
        };

        file-picker.hidden = false;

        statusline = {
          separator = "│";
          left = ["mode" "spacer" "spinner" "version-control" "spacer" "file-name" "file-modification-indicator"];
          center = [];
          right = ["diagnostics" "workspace-diagnostics" "selections" "position" "position-percentage" "file-type"];

          mode = {
            normal = "NORMAL";
            insert = "INSERT";
            select = "VISUAL";
          };
        };

        lsp.display-inlay-hints = true;
      };

      keys.normal = {
        z = {
          w = ":set soft-wrap.enable true";
          W = ":set soft-wrap.enable false";
        };

        "tab" = ":buffer-next";
        "S-tab" = ":buffer-previous";
        "C-p" = ":lsp-workspace-command tinymist.pinMain \"%sh{realpath %{buffer_name}}\"";
        "C-w" = ":buffer-close";
        "backspace" = "goto_next_diag";
        "X" = ["select_mode" "extend_line"];

        # Interactive TTY yazi picker link
        C-y = ":sh yazi \"%{buffer_name}\" --chooser-file=/tmp/yazi-helix-picker; if [ -f /tmp/yazi-helix-picker ]; then hx_open=$(cat /tmp/yazi-helix-picker); rm -f /tmp/yazi-helix-picker; helix -c \":open '$hx_open'\"; fi";

        space = {
          T = ":sh typst compile \"%{buffer_name}\"";
          x = ":toggle whitespace.render all none";
        };
      };
    };
  };

  # Queries are looked up by language name, so "context" needs its own,
  # here just LaTeX's.
  xdg.configFile = lib.genAttrs [
    "helix/runtime/queries/context/highlights.scm"
    "helix/runtime/queries/context/textobjects.scm"
  ] (_: {text = "; inherits: latex\n";});
}
