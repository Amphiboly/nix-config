---
name: context-lookup
description: This skill should be used when the user is working on a ConTeXt document or project, asks about ConTeXt commands (e.g. "\setupalign", "\definefont"), asks how to configure or use any ConTeXt feature, needs to look up ConTeXt syntax or options, is debugging a ConTeXt error, or wants to understand ConTeXt internals. ConTeXt is a TeX-based typesetting system (not LaTeX).
user-invocable: true
allowed-tools: Read, Grep, Glob, Bash(rg *), Bash(/path/to/context-corpus/.env/bin/sqlite3 /path/to/context-corpus/context.db *)
---

# ConTeXt Reference Lookup

A local, pinned reference corpus lives in `/path/to/context-corpus/`.
Its `REFERENCE.md` has the full layout, the SQL schema and more recipes;
read it the first time you need anything beyond the basics below.

Don't rely on training data alone: ConTeXt LMTX evolves quickly. **Authority
order: source > interface > manuals > mailing list > wiki.**

## Paths (`C=/path/to/context-corpus/sources`)

| Path | Use for |
|---|---|
| `$C/interface/commands/<name>.md` | **First stop for any `\command`**: syntax, every parameter and value, defaults, defining source file. Generated from ConTeXt's own `context-en.xml`. |
| `$C/mkxl/` | LMTX source: `*.mkxl` = TeX layer (interfaces, defaults), `*.lmt` = Lua layer (behaviour). Ground truth. |
| `$C/manuals/<gen>/<manual>/*.tex` | TeX sources of the official manuals, in upstream's generation folders. `mkxl/`: `luametatex/` (engine primitives), `beyond/`, `ontarget/`, `luametafun/`, `moretocome/` (release notes)… `mkiv/`: `lowlevel/` (expansion, registers, conditionals, alignments…; written for LMTX), `metafun/`, `math/`, `details/`, `xtables/`… `mkii/`: historic. The folder is upstream's filing, not a guarantee: check the manual's own text for MkIV-only material. |
| `$C/luametatex/` | engine C source, for primitives |
| `$C/wiki/` | ConTeXt Garden wiki as Markdown (`Command/<name>.md`, topic dirs like `Tables/`, `Mathematics/`). Good examples; often outdated. |
| `/path/to/context-corpus/mail/threads/<year>/` | ntg-context mailing list, 2002→now, one Markdown file per thread (only new text, quotes stripped). Real-world problems and Hans/Wolfgang's answers. **Check the year**: pre-2015 answers are often MkII/MkIV. |

Source file prefixes: `spac-` spacing/alignment, `typo-` typography, `font-` fonts,
`math-` math, `tabl-` tables, `strc-` structure (sections, lists, refs), `page-`
page builder/columns/floats, `node-` node processing, `grph-` graphics, `lang-`
languages, `layo-` layout, `attr-` attributes/colour, `anch-` positioning,
`pack-` boxes/framed, `lpdf-` PDF backend, `meta-`/`mlib-` MetaPost, `core-`/`syst-` core.

## SQL (fast ranked search, also over mail)

Run with `/path/to/context-corpus/.env/bin/sqlite3 /path/to/context-corpus/context.db "<query>"`.

```sql
-- what is known about a command (files, wiki page, how much the list discusses it)
SELECT * FROM commands WHERE name = 'setuphead';
-- recent list threads where authors used a command
SELECT t.last_date, t.subject, t.path FROM mentions x JOIN messages m ON m.id = x.message_id
  JOIN threads t ON t.id = m.thread_id WHERE x.cs = 'setuphead'
  GROUP BY t.id ORDER BY t.last_date DESC LIMIT 15;
-- full-text over the list (FTS5: AND/OR/NOT, "phrases", prefix*)
SELECT m.date, m.from_name, t.path FROM messages_fts f JOIN messages m ON m.id = f.rowid
  JOIN threads t ON t.id = m.thread_id WHERE messages_fts MATCH 'numbercommand AND setuphead'
  ORDER BY m.date DESC LIMIT 15;
-- full-text over docs (kind: wiki | interface | manual | source)
SELECT kind, path FROM docs_fts JOIN docs d ON d.id = docs_fts.rowid
  WHERE docs_fts MATCH 'hyphenation' AND kind = 'manual' ORDER BY rank LIMIT 10;
```

Then `Read` the `path` returned (thread paths are relative to
`/path/to/context-corpus/mail/threads/`; doc paths to `sources/`).

## Workflow

**Known command (e.g. `\setupalign`)**
1. Read `$C/interface/commands/setupalign.md` — parameters, values, defaults, defining file.
2. Open that file in `$C/mkxl/` (e.g. `spac-ali.mkxl`) for the real defaults/behaviour, and the same-prefix `.lmt` for Lua internals.
3. For usage examples or gotchas: `$C/wiki/Command/setupalign.md`, then the `mentions` query above for recent list threads.

**Feature / topic**
1. `rg -l <keyword> $C/manuals` and the docs FTS query to find the relevant manual chapter.
2. `rg <keyword> $C/mkxl` for the actual interface.
3. Mailing list FTS for how others solved it — prefer recent threads.

**Unknown command name**: `rg -l <keyword> $C/interface/commands` or
`SELECT name, syntax FROM commands WHERE name LIKE '%keyword%'`.

**Debugging unexpected behaviour**: source is authoritative (`.mkxl` for the
option, `.lmt` for the logic); then search the list for the error message text
(FTS phrase query) — someone has usually hit it before.

## The ConTeXt that actually runs

The corpus is pinned (`/path/to/context-corpus/pins.json`) and may differ from the installed
version. When debugging behaviour, also check the installed source:
`$(dirname $(readlink -f $(which context)))/../tex/texmf-context/tex/context/base/mkxl`
(its `context.mkxl` has `\contextversion`; `main.log` names the files used).

## Verify, don't eyeball

Typographic fixes are often too small to judge from a render. Measure:
- widths: `\setbox0\hbox{“\emph{A}}\writestatus{W}{\the\wd0}` (compare with the parts: a missing or extra kern shows up exactly);
- Lua decisions: `logs.report("TAG", ...)` inside the function, then `grep TAG file.log | sort | uniq -c`;
- output: `pdftotext -bbox[-layout]` gives word/line boxes (heights reveal size changes, gaps reveal spacing); `pdftoppm -r 1000 -x -y -W -H` crops a spot for a close look.
Reproduce in a minimal file first, then with the project's preamble, and bisect the preamble.

## Notes

- Options are almost always keywords (`left`, `yes`, `small`), not arbitrary values.
- `\setup*` configures, `\define*` creates instances; `inherits all parameters of \X` in an interface page means: see `X.md`.
- Wiki and pre-LMTX mail may describe MkIV/MkII behaviour; LMTX (`.mkxl`/`.lmt`) is what runs.
- Exception: some older projects still run MkIV, with `context --luatex` (a Makefile setting
  `--luatex`, say). Check how the project is run before choosing a source. For those, the
  TeX and Lua layers are `$C/source/tex/context/base/mkiv/` (`*.mkiv`/`*.mkvi` and `*.lua`),
  not `$C/mkxl/`, and MkIV-era list answers and wiki pages apply.
