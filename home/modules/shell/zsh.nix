# home/modules/shell/zsh.nix
#
# Note: the manual `zoxide init zsh` eval that used to live here is gone --
# it was a redundant double-init; programs.zoxide.enableZshIntegration
# (fzf-zoxide.nix) already sources it.
{pkgs, ...}: {
  home.packages = with pkgs; [
    zsh-completions
  ];

  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    # following lets fzf have ctrl-r, atuin will use Up-Arrow
    flags = ["--disable-ctrl-r"];
    settings = {
      filter_mode_shell_up_key_binding = "global"; # or host, or session
      style = "full"; # or compact for one-line per
      inline_height = 20;
      auto_sync = false;
      update_check = false;
      sync_address = "http://localhost:0"; # dummy address to satisfy
    };
  };

  programs.zsh = {
    enable = true;
    shellAliases = {
      cat = "bat";
      ls = "eza --icons --color=auto --color-scale=all --icons=auto";
      la = "eza --icons --color=auto --color-scale=all --icons=auto -la";
      ll = "eza --icons --color=auto --color-scale=all --icons=auto -ll";
      lm = "eza --icons --color=auto --color-scale=all --icons=auto -ll -s modified";
      toggle-panel = "pkill -f 'kitty +kitten panel' || nohup kitty +kitten panel --edge=background btop > /dev/null 2>&1 &";
      tree = "eza --icons --tree";
      ffetch = "fastfetch -c all.jsonc";
      grep = "rg --color=auto";
      diff = "diff --color=auto";
      ssh = "kitty +kitten ssh";
      ollama = "OLLAMA_NUM_PARALLEL=1 ollama";
    };

    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    ## Atuin over-rides these, but leave in so atuin is easier to remove.
    historySubstringSearch = {
      enable = true;
      searchUpKey = ["^[[A"];
      searchDownKey = ["^[[B"];
    };
    history = {
      size = 50000;
      path = "$HOME/.zsh_history";
      share = true;
      ignoreDups = true;
      ignoreSpace = true;
      expireDuplicatesFirst = true;
    };
    initContent = ''
      export FZF_DEFAULT_COMMAND="${pkgs.fd}/bin/fd --type f --hidden --strip-cwd-prefix"
      # Noctalia's fzf community template (noctalia-dev/community-templates,
      # fetched by Noctalia itself) renders noctalia.sh from the shell
      # palette; sourced, it appends --color options to FZF_DEFAULT_OPTS.
      # Palette changes reach new shells. Since its 2026-12-13 update the
      # script, written for bash, first parses a non-empty FZF_DEFAULT_OPTS
      # to drop old --color options with `read -n1`, which zsh rejects
      # ("read:49: bad option: -1"). So it is sourced with the variable empty, skipping that
      # loop, and our options go in front of its colours. Setting them here
      # each time also resets nested shells, so colours aren't added twice.
      fzf_opts="--height=60% --layout=reverse --border=rounded --prompt=\"  \" --pointer=\"  \" --preview-window=right:65%:wrap:border-left"
      fzf_theme=''${XDG_CONFIG_HOME:-$HOME/.config}/fzf/themes/noctalia.sh
      if [[ -r $fzf_theme ]]; then
        FZF_DEFAULT_OPTS=
        source $fzf_theme
        export FZF_DEFAULT_OPTS="$fzf_opts"$'\n'"$FZF_DEFAULT_OPTS"
      else
        export FZF_DEFAULT_OPTS="$fzf_opts"
      fi
      unset fzf_opts fzf_theme

      bindkey -v
      export KEYTIMEOUT=1
      bindkey '^?' backward-delete-char
      bindkey '^H' backward-delete-char
      bindkey '^w' backward-kill-word
      # Atuin replaces the following, left here in case atuin gets removed
      # bindkey '^r' history-incremental-search-backward

      # ---------------------------------------------------------
      #   Custom Shell Functions & Initializations
      # ---------------------------------------------------------

      # 1. Custom Yazi traversal function
      y() {
         local tmp
         tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
         command yazi "$@" --cwd-file="$tmp"
         if [ -f "$tmp" ]; then
             cwd="$(cat "$tmp")"
             if [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && [ -d "$cwd" ]; then
                 builtin cd -- "$cwd"
             fi
             rm -f -- "$tmp"
         fi
      }

      # 2. Workspace Project Aware Helix launch: with no arguments, open
      #    helix's file picker at the project root, which is the git
      #    toplevel or else the nearest directory upward holding a
      #    flake.nix. Outside any project, a scratch buffer. With
      #    arguments, plain hx. The search goes up, never down: a
      #    downward find from ~ walks the rclone mount (~/DropboxCloud)
      #    and hangs before hx starts.
      hx() {
          if (( $# )); then
              command hx "$@"
              return
          fi
          local root dir=$PWD
          root=$(git rev-parse --show-toplevel 2>/dev/null)
          while [[ -z $root && $dir != / ]]; do
              [[ -e $dir/flake.nix ]] && root=$dir
              dir=$dir:h
          done
          if [[ -n $root ]]; then
              (cd "$root" && command hx .)
          else
              command hx
          fi
      }

      # 3. Fastfetch environment detection logo engine
      fastfetch_dynamic() {
         export FF_LOGO="${../../../assets/NixOS.png}"
         command fastfetch --logo "$FF_LOGO" --logo-type kitty --logo-width 27 --logo-height 12 "$@"
      }

      if [[ -o interactive ]]; then
          alias fastfetch="fastfetch_dynamic"
          # SKIP_FASTFETCH: set by a launcher that wants a bare prompt (kdev's
          # docked shell, kitty-dev-session.nix). Unset so shells started
          # from this one show fastfetch as usual.
          [[ -z "$SKIP_FASTFETCH" ]] && fastfetch_dynamic
          unset SKIP_FASTFETCH

          # added 2026-09-06
          unset ZSH_AUTOSUGGEST_USE_ASYNC
          if [[ "$TERM" == "xterm-ghostty" || -n "$GHOSTTY_BIN_DIR" ]]; then
            export TERM=xterm-256color
          fi
          if [[ -n "$KITTY_PID" || -n "$KITTY_WINDOW_ID" ]]; then
            export KITTY_SHELL_INTEGRATION=none
          fi

      fi

      # Commented out 2026-08-24 -- kitty should be sufficient
      # # AUTOMATIC WORKSPACE PERSISTENCE (ZELLIJ INTERACTIVE INITIALIZATION)
      # # 1. Ensure the shell is interactive and not already inside an active Zellij workspace
      # if [[ -o interactive && -z "$ZELLIJ" && "$TERM_PROGRAM" != "vscode" ]]; then
      #     # 2. Check if a master session already exists to hook back into
      #     if zellij list-sessions 2>/dev/null | grep -q "default"; then
      #         exec zellij attach "default"
      #     else
      #         # 3. Create a fresh session and force Locked mode to prevent key collisions
      #         exec zellij options --default-mode locked --theme dracula --simplified-ui true
      #     fi
      # fi

      if [ -e "$HOME/.nix-profile/etc/profile.d/nix.sh" ]; then . "$HOME/.nix-profile/etc/profile.d/nix.sh"; fi

      # Silence the new user configuration prompt for empty home directories
      [[ -f ~/.zshrc || -f ~/.zprofile ]] || export ZDOTDIR="/etc"
    '';
  };
}
