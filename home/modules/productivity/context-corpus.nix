# home/modules/productivity/context-corpus.nix
#
# The Claude Code skill for a local ConTeXt reference corpus: the LMTX
# source, the manuals' sources, a command reference generated from
# ConTeXt's interface files, the wiki, and the ntg-context list back to
# 2002, indexed in SQLite. Both the corpus scripts and the skill came
# from a fellow ConTeXt user (2026-12-24); the skill is his, with the
# paths filled in and a note on MkIV projects.
#
# The corpus is not built by Nix: its mail mirror and index change
# daily. It lives in ~/.local/share/context-corpus, outside ~/Projects
# so that Syncthing doesn't carry its links into this host's store to
# datum. Set up and refreshed by hand there:
#
#   ~/.local/share/context-corpus/update             # new mail, reindex
#   ~/.local/share/context-corpus/update --upgrade   # newest ConTeXt and wiki
#
# Its pins.json names a ConTeXt commit; keep it at the one in
# pkgs/context-lmtx/context.json so that the corpus matches what runs.
# Imported by nostrum only: datum has no corpus.
{config, ...}: let
  corpus = "${config.home.homeDirectory}/.local/share/context-corpus";
in {
  home.file.".claude/skills/context-lookup/SKILL.md".text =
    builtins.replaceStrings ["/path/to/context-corpus"] [corpus]
    (builtins.readFile ../../../assets/claude/context-lookup-SKILL.md);
}
