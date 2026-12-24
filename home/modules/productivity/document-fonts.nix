# home/modules/productivity/document-fonts.nix
#
# Typefaces for both general desktop use (fontconfig) and ConTeXt (OSFONTDIR).
#
# UnifrakturMaguntia isn't in nixpkgs, so it's built from the OFL-licensed
# copy vendored under assets/fonts/ (OFL permits redistribution, so this is
# safe to commit). msjh*.ttc (regular, bold, light) and times.ttf are
# proprietary Microsoft fonts licensed only for use on Windows systems Rik
# owns, NOT for redistribution -- their bytes must never enter git history
# or the Nix store. They live outside the repo in
# ~/.local/share/fonts-private/, carried by the home backup and restored
# with the home. A fontconfig file adds that directory to fontconfig's
# search path, and OSFONTDIR points ConTeXt at it too. A fresh clone
# builds without them; fontconfig skips the directory until the files
# are back. (Until 2026-12-23 Home Manager linked each file into
# ~/.local/share/fonts instead.)
{
  pkgs,
  lib,
  config,
  ...
}: let
  fontAssetsDir = ../../../assets/fonts;
  windowsFontsDir = config.home.homeDirectory + "/.local/share/fonts-private";

  unifrakturMaguntia =
    pkgs.runCommand "unifraktur-maguntia" {
      nativeBuildInputs = [pkgs.unzip];
    } ''
      mkdir -p $out/share/fonts/truetype
      unzip -j ${fontAssetsDir}/UnifrakturMaguntia.2017-03-19.zip \
        'UnifrakturMaguntia.2017-03-19/UnifrakturMaguntia.ttf' \
        -d $out/share/fonts/truetype
    '';
in {
  fonts.fontconfig = {
    enable = true;
    # ~/.config/fontconfig/conf.d/10-hm-fonts-private.conf
    configFile.fonts-private = {
      # Explicit: with home.stateVersion below 26.11, Home Manager leaves a
      # new configFile entry off by default (and warns).
      enable = true;
      priority = 10;
      text = ''
        <?xml version="1.0"?>
        <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
        <fontconfig>
          <dir>${windowsFontsDir}</dir>
        </fontconfig>
      '';
    };
  };

  home = {
    packages = [pkgs.libertinus unifrakturMaguntia];

    # ConTeXt (LMTX) doesn't read fontconfig; it scans OSFONTDIR itself, so
    # the same font set needs to be surfaced here too. After any change,
    # run `mtxrun --script fonts --reload` (and the same with
    # `--engine=luatex` for MkIV) before using a font by name.
    sessionVariables.OSFONTDIR = lib.concatStringsSep ":" [
      "${pkgs.libertinus}/share/fonts"
      "${unifrakturMaguntia}/share/fonts"
      windowsFontsDir
    ];
  };
}
