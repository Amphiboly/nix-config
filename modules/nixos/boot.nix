# modules/nixos/boot.nix
{pkgs, ...}: {
  boot = {
    # Forces your architecture to compile and track the absolute latest
    # stable upstream Linux release branch instead of standard LTS lines.
    #kernelPackages = pkgs.linuxKernel.packages.linux_7_1;

    # Track whatever the latest stable release is in nixpkgs, from
    # cache.nixos.org. (The CachyOS kernel from xddxdd/nix-cachyos-kernel was
    # used until 2026-10-15, when its binary cache was shut down after a
    # compromise; see the commit that removed it.)
    kernelPackages = pkgs.linuxPackages_latest;

    loader = {
      systemd-boot = {
        enable = true;
        # The boot menu's text mode (lanzaboote copies this into its
        # loader.conf; secure-boot.nix). The glyphs are the firmware's
        # bitmap font, so the mode decides how big the text looks, and
        # `r` at the menu cycles through the modes to compare. "auto"
        # lets systemd-boot pick; the default ("keep") inherits a mode
        # that truncated entry titles on the old datum. A host that wants
        # a particular mode sets boot.lanzaboote.settings.console-mode
        # (datum: 3), since nixpkgs' enum here omits 3 and 4. nostrum's
        # firmware draws the same small font in all seven of its modes
        # (tried 2026-12-23), so it stays on auto.
        consoleMode = "auto";
      };
      efi.canTouchEfiVariables = true;
    };
    supportedFilesystems = ["btrfs" "cifs"];

    # No uvcvideo quirks; the 15-ch's built-in camera needs none. (A
    # `quirks=0x102` once lived here for the previous hardware's broken
    # camera and never helped; see commit c2c5199.)
  };

  time.timeZone = "America/New_York";
}
