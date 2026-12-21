# home/modules/unix-tools/ripgrep.nix
#
# rg with a config file (~/.config/ripgrep/ripgreprc; Home Manager sets
# RIPGREP_CONFIG_PATH to it). grep is plain grep again: it was aliased to
# rg until 2026-12-21, which broke grep's own flags and habits.
#
# - smart-case: case-insensitive unless the pattern has an uppercase
#   letter.
# - max-columns=85 with max-columns-preview: a longer matching line shows
#   its first 85 columns and a count of the matches cut off, instead of
#   filling the screen (minified JS, lock files, base64). 85 so a cut line
#   fits nostrum's 111-column tile: "1234:" (5) + 85 + " [... 12 more
#   matches]" (22) = 112 at worst, 111 for files under 1000 lines. Piped
#   output (no colour) gets " [... omitted end of long line]" instead.
#   `rg -M0` lifts the limit for one run.
# - color=auto is rg's default anyway; listed so the file says it.
#
# Anything run from the session's environment reads this file too, scripts
# included. `rg --no-config` ignores it.
_: {
  programs.ripgrep = {
    enable = true;
    arguments = [
      "--color=auto"
      "--smart-case"
      "--max-columns=85"
      "--max-columns-preview"
    ];
  };
}
