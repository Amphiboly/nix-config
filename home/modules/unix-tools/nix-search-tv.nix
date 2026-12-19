# home/modules/unix-tools/nix-search-tv.nix
#
# nix-search-tv: fuzzy search over nixpkgs, Home Manager and NixOS options.
# `ns` is upstream's fzf front end (nixpkgs.sh from the package source, so it
# moves with the package). Ctrl-N/H/A switch between nixpkgs, Home Manager
# and all indexes; Ctrl-O opens the homepage, Ctrl-S the source, Ctrl-I a
# nix-shell with the package (works here: NIX_PATH has nixpkgs=flake:nixpkgs).
# The first run downloads the indexes.
#
# No television: nix-search-tv began as a television channel, but `ns`
# drives it through fzf instead (enableTelevisionIntegration stays off).
{pkgs, ...}: {
  # Installs nix-search-tv itself and owns its config
  # (~/.config/nix-search-tv/config.json, via `settings`).
  programs.nix-search-tv.enable = true;

  home.packages = [
    (pkgs.writeShellApplication {
      name = "ns";
      runtimeInputs = [pkgs.fzf pkgs.nix-search-tv];
      text = builtins.readFile "${pkgs.nix-search-tv.src}/nixpkgs.sh";
    })
  ];
}
