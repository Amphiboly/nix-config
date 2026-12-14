# home/modules/productivity/maud.nix
#
# maud (github:ikarius/maud): a Markdown reader, not an editor. Write in
# vim or Helix, keep `maud file.md` open beside it; it redraws on every
# save and jumps to the change. Not in nixpkgs; built from source in
# pkgs/maud. Added 2026-12-14 on datum, to try out; on nostrum the same day.
#
# The desktop entry claims text/markdown but isn't made the default:
# that stays with xdg.nix. Its optional ~/.config/maud/config.toml is left
# to maud.
#
# Fonts: maud's defaults are Inter (body), Inter Display (headings; in
# Inter 4's Inter.ttc) and JetBrains Mono (code). Without them it falls
# back to fontconfig's sans-serif/monospace (DejaVu) and says so on
# stderr. The system's nerd-fonts.jetbrains-mono doesn't count: its
# family is "JetBrainsMono Nerd Font Mono". Home Manager's fontconfig is
# on in document-fonts.nix. After a font change, maud's diagram engine
# wants ~/.cache/mmdr cleared (its manual).
#
# Editor keys, here rather than in the editor modules so they come and go
# with maud (both modules merge these into their own settings):
#   vim    <leader>m  (\m): job_start with stoponexit '' so maud outlives
#          vim, and its I/O to null so vim keeps no channel open to it.
#   Helix  Space m: upstream's binding; `setsid -f` detaches it likewise.
# Each press starts another maud window (its docs mention no reuse).
{pkgs, ...}: {
  home.packages = [
    (pkgs.callPackage ../../../pkgs/maud {})
    pkgs.inter
    pkgs.jetbrains-mono
  ];

  programs.vim.extraConfig = ''
    " Open the current file in maud (home/modules/productivity/maud.nix)
    nnoremap <silent> <leader>m :call job_start(['maud', expand('%:p')], {'in_io': 'null', 'out_io': 'null', 'err_io': 'null', 'stoponexit': '''})<CR>
  '';

  programs.helix.settings.keys.normal.space.m = ":sh setsid -f maud \"%{buffer_name}\" >/dev/null 2>&1";
}
