# home/modules/unix-tools/cli-utils.nix
{
  inputs,
  pkgs,
  ...
}: {
  home.packages = with pkgs; [
    # Shell tools
    bat
    dust
    eza
    fastfetch
    fd
    jq
    shellcheck
    yazi

    # Nix utilities
    alejandra
    deadnix
    inputs.nib.packages.${pkgs.stdenv.hostPlatform.system}.default # flake.nix
    nil
    nix-olde
    nvd
    statix

    # Version control
    gh

    # Foundational Unix Utility Layer left out by NixOS:
    btop
    e2fsprogs
    file
    gnumake
    tree
    unzip
    which

    # PDF checks: pdffonts (every font embedded and subset?), pdfinfo
    # (page size, page count, version). Was the Misquotation book's dev
    # shell until 2026-12-22.
    poppler-utils

    # wget2: faster/HTTP2-capable successor to wget. Nixpkgs only installs
    # the wget2 binary, so symlink it as `wget` too -- scripts and muscle
    # memory both key on that name, and a shellAlias wouldn't cover scripts.
    (wget2.overrideAttrs (old: {
      postInstall =
        (old.postInstall or "")
        + ''
          ln -s $out/bin/wget2 $out/bin/wget
        '';
    }))

    # Just for fun (or the animal names)
    cmatrix
    cowsay
    tealdeer

    # 1Password lives in modules/nixos/onepassword.nix instead: the GUI needs
    # a setuid browser-support helper and a polkit policy that a home.packages
    # entry cannot provide, and both programs._1password{,-gui} already put
    # their packages in environment.systemPackages.
  ];
}
