# ConTeXt LMTX built from a pinned commit of the contextgarden/context
# mirror, laid out like the standalone distribution, plus LuaTeX for MkIV.
#
# Adapted (2026-12-24) from the recipe a fellow NixOS/ConTeXt user shared:
# this file was his context.nix, and luametatex.nix, context-fonts.nix,
# context.json and update.sh are his too. It replaced a build that ran
# Pragma's installer inside a fixed-output derivation: that recorded
# whatever the server had on the day, so once the download was garbage
# collected, the next rebuild failed with a hash mismatch as soon as
# upstream had moved on. The pin here always builds, and luametatex is
# compiled from the same commit rather than patched from a prebuilt binary.
#
# UPDATING: run ./update.sh (or ./update.sh <rev>), which moves
# context.json to the mirror's latest commit and reads the ConTeXt and
# LuaMetaTeX versions from it, then rebuild. The mirror can trail Pragma's
# own release by some hours; an announced version may not be there yet.
# The distribution fonts (context-fonts.nix) have a pin of their own,
# bumped by hand.
#
# MkIV: `context --luatex` runs LuaTeX against the same texmf-context
# (which still carries base/mkiv). LuaTeX comes from nixpkgs' TeX Live
# build (texlive.bin.luatex), not from Pragma, so it is the TeX Live
# release's version; ConTeXt needs 1.10 or later. Each engine makes its
# own format on first use, or with `context --make` / `context --luatex
# --make`.
#
# The layout follows the wiki's "Manual Compilation" routine
# (https://wiki.contextgarden.net/Manual_Compilation): texmf-context from the
# mirror, the distribution fonts in texmf/fonts, contextcnf.lua copied as
# texmfcnf.lua, luametatex in texmf-linux-64/bin with context and mtxrun
# linked to it beside their Lua scripts, then `mtxrun --generate`.
#
# Other sources:
# - Max Chernoff, who packages ConTeXt for TeX Live
#   (https://github.com/gucci-on-fleek/context-packaging), in the ntg-context
#   thread "Compiling ConTeXt from source on NixOS" (August 2025): the
#   binaries can live anywhere as long as context.lua and mtxrun.lua sit
#   beside them; texmfcnf.lua may need its paths adjusted (his examples:
#   files/texmfcnf.lua there, and web2c/texlivecnf.lua in ConTeXt); and
#   `context --make` plus a test document is the check of a sound install,
#   since a wrong path shows up as "unknown script 'context.lua'"
#   (tests.hello).
# - Hans Hagen, same thread: the tree may be read-only, but ConTeXt needs a
#   writable cache and takes the first writable path in TEXMFCACHE.
# - NixOS/nixpkgs#223122 (apfelkuchen6, 2023, not merged): luametatex with
#   plain CMake, the trees linked instead of copied, a reproducible file
#   database, the hello test, and the font licences.
#
# Fonts are found through OSFONTDIR at run time, so commercial fonts stay out
# of the store; fontSetups only carries their typescripts and goodies. The
# wrappers append the usual font directories to OSFONTDIR rather than
# replace it, so the value document-fonts.nix sets is kept.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  callPackage,
  buildEnv,
  makeWrapper,
  libfaketime,
  runCommand,
  texlive,
  source ? lib.importJSON ./context.json,
  withLuatex ? true, # MkIV: `context --luatex`
  modules ? [], # extra TDS trees (third-party modules), merged into texmf-modules
  fontSetups ? [], # TDS trees with typescripts and goodies, merged into texmf-fonts
}: let
  inherit (source) version;

  src = fetchFromGitHub {
    owner = "contextgarden";
    repo = "context";
    inherit (source) rev hash;
  };

  luametatex = callPackage ./luametatex.nix {
    contextSrc = src;
    version = source.luametatexVersion;
  };
  inherit (texlive.bin) luatex;
  fonts = callPackage ./context-fonts.nix {};

  texmf-modules = buildEnv {
    name = "context-texmf-modules";
    paths = modules;
  };

  texmf-fonts = buildEnv {
    name = "context-texmf-fonts";
    paths = fontSetups;
  };

  root = "$out/tex";
  bin = "${root}/texmf-linux-64/bin";
  exes = ["context" "mtxrun"] ++ lib.optional withLuatex "luatex";

  # context can exit 0 even when it fails (NixOS/nixpkgs#298355), hence the
  # check for the PDF.
  helloTest = name: engineFlag:
    runCommand "context-lmtx-test-${name}" {
      nativeBuildInputs = [finalPackage];
    } ''
      export HOME=$TMPDIR
      cat > hello.tex <<'EOF'
      \starttext
      \startsection[title={Hello}]
        \input knuth
      \stopsection
      \stoptext
      EOF
      context ${engineFlag} --make
      context ${engineFlag} --batchmode hello.tex
      test -s hello.pdf
      install -Dm644 hello.pdf $out/hello.pdf
    '';

  finalPackage = stdenvNoCC.mkDerivation {
    pname = "context-lmtx";
    inherit version;

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    strictDeps = true;

    nativeBuildInputs = [makeWrapper libfaketime];

    installPhase = ''
      runHook preInstall

      mkdir -p ${bin} ${root}/texmf/web2c
      ln -s ${src} ${root}/texmf-context
      ln -s ${fonts} ${root}/texmf/fonts
      ln -s ${texmf-modules} ${root}/texmf-modules
      ln -s ${texmf-fonts} ${root}/texmf-fonts

      substitute ${src}/web2c/contextcnf.lua ${root}/texmf/web2c/texmfcnf.lua \
        --replace-fail 'TEXMFCACHE      = "$SELFAUTOPARENT/texmf-cache",' \
                       'TEXMFCACHE      = "$SELFAUTOPARENT/texmf-cache;$HOME/.cache/context",'

      ln -s ${luametatex}/bin/luametatex ${bin}/luametatex
      ln -s luametatex ${bin}/context
      ln -s luametatex ${bin}/mtxrun
      cp ${src}/scripts/context/lua/{context,mtxrun}.{lmt,lua} ${bin}/
      # Copied, not linked: LuaTeX finds its tree from os.selfdir, which
      # resolves links, and a link would send it to texlive's store path.
      ${lib.optionalString withLuatex "install -m755 ${luatex}/bin/luatex ${bin}/luatex"}

      # a fixed uuid and a stopped clock make the file database reproducible
      substitute ${src}/scripts/context/lua/mtxrun.lmt ${bin}/mtxrun.lmt \
        --replace-fail "osuuid()" "'e2402e51-133d-4c73-a278-006ea4ed734f'"
      HOME=$TMPDIR SELFAUTOPARENT=${root} \
        faketime -f '@1980-01-01 00:00:00' ${bin}/mtxrun --generate
      cp -f ${src}/scripts/context/lua/mtxrun.lmt ${bin}/mtxrun.lmt

      # OSFONTDIR: the system and user font directories are appended to any
      # value already in the environment, rather than replacing it, so that a
      # project (a shell.nix, a Makefile) can bring its own fonts. $HOME and
      # $USER are only known at run time. New fonts only show up for name:
      # after `mtxrun --script fonts --reload` (the name database is cached).
      # The bin directory goes on PATH so that `context --luatex` finds the
      # engine beside the scripts.
      for exe in ${lib.concatStringsSep " " exes}; do
        makeWrapper ${bin}/$exe $out/bin/$exe \
          --set SELFAUTOPARENT ${root} \
          --prefix PATH : ${bin} \
          --run 'OSFONTDIR="''${OSFONTDIR:+$OSFONTDIR:}/run/current-system/sw/share/X11/fonts"' \
          --run 'OSFONTDIR="$OSFONTDIR:/run/current-system/sw/share/fonts"' \
          --run 'OSFONTDIR="$OSFONTDIR:$HOME/.local/share/fonts"' \
          --run 'OSFONTDIR="$OSFONTDIR:$HOME/.nix-profile/share/fonts"' \
          --run 'OSFONTDIR="$OSFONTDIR:/etc/profiles/per-user/$USER/share/fonts"' \
          --run 'export OSFONTDIR'
      done

      runHook postInstall
    '';

    passthru =
      {
        inherit luametatex fonts src;
        updateScript = ./update.sh;
        tests =
          {hello = helloTest "hello" "";}
          // lib.optionalAttrs withLuatex {hello-mkiv = helloTest "hello-mkiv" "--luatex";};
      }
      // lib.optionalAttrs withLuatex {inherit luatex;};

    meta = {
      description = "ConTeXt LMTX, the TeX-based typesetting system, as Pragma ADE releases it";
      homepage = "https://wiki.contextgarden.net";
      license = with lib.licenses; [gpl2Plus cc-by-sa-40] ++ fonts.meta.license;
      mainProgram = "context";
      platforms = lib.platforms.unix;
      priority = -1;
    };
  };
in
  finalPackage
