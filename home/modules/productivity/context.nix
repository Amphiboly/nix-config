# home/modules/productivity/context.nix
#
# ConTeXt LMTX (and MkIV, through `context --luatex`), built from a pinned
# commit of the contextgarden mirror instead of texlive.context, frozen to
# TeX Live's yearly release; ../../../pkgs/context-lmtx says how to update
# it. Its fonts (OSFONTDIR) are set up in document-fonts.nix. Moved out of
# office.nix on 2026-12-23.
#
# The manuals ship inside the distribution (doc/context/documents), but
# at a store path that changes with every update, and the standalone
# distribution has no texdoc. So:
#   - ~/.local/share/doc/context links to the current build's documents
#     (manuals/{mkii,mkiv,mkxl}, qrcs, leaflets, magazines, specials):
#     a fixed place to browse, or to pin in Luciole's places panel.
#   - `ctxdoc [words]` picks one with fzf (the words prefill the filter;
#     a single match opens at once) and opens it in zathura, detached
#     from the terminal.
{pkgs, ...}: let
  context = pkgs.callPackage ../../../pkgs/context-lmtx {};
  docs = "${context}/tex/texmf-context/doc/context/documents/general";

  ctxdoc = pkgs.writeShellApplication {
    name = "ctxdoc";
    runtimeInputs = with pkgs; [findutils coreutils fzf zathura util-linux];
    text = ''
      cd ${docs}
      pick=$(find . -name '*.pdf' -printf '%P\n' | sort |
        fzf --query="$*" --select-1 --exit-0 --prompt='ConTeXt doc> ') || exit 0
      setsid -f zathura "${docs}/$pick" > /dev/null 2>&1
    '';
  };
in {
  home.packages = [context ctxdoc];

  xdg.dataFile."doc/context".source = docs;
}
