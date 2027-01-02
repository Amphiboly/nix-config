# modules/nixos/desktop/shared-services.nix
#
# The system services either desktop here (Umbriel/Noctalia, Pollen) needs, which a full
# desktop module would otherwise provide. Every one of these used to arrive
# only as a mkDefault from nixpkgs' COSMIC module (traced with
# definitionsWithLocations); they were declared here (2026-10-29, and
# at-spi2/Qt on 2026-11-03) so that removing COSMIC, done 2026-11-03,
# switched nothing off. Other DEs aren't a drop-in either: Plasma brings
# neither gnome-keyring nor gvfs.
#
# Only system-wide pieces belong here. Session pieces (the polkit agent,
# tray applets) run inside one desktop's session and never reach the
# others; for Umbriel the polkit agent is Noctalia's own (`polkit_agent`
# in assets/<user>/noctalia.toml).
{
  lib,
  pkgs,
  ...
}: {
  services = {
    # Battery state for Noctalia and the critical-battery action
    # (PercentageAction/CriticalPowerAction), and the history that
    # docs/known-issues-datum.md section 1 reads (datum's battery packs).
    upower.enable = true;

    # Secret Service provider (gnome-keyring over KWallet, 2026-10-27).
    # The login keyring has a blank password on purpose (users/default.nix),
    # so biometric logins find it open. Its SSH agent stays off
    # (onepassword.nix).
    gnome.gnome-keyring.enable = true;

    # Trash, MTP and smb:// for GUI file managers; also pulls in udisks2.
    gvfs.enable = true;

    # The accessibility bus. GTK apps look for it at startup and log
    # "Couldn't connect to accessibility bus" without it.
    gnome.at-spi2-core.enable = true;
  };

  # The keyring gets no password at login (2026-12-30). nixpkgs puts
  # pam_gnome_keyring in login's auth phase (greetd's auth is login's on
  # both hosts: a substack on datum, a copy on nostrum), where it keeps
  # whatever was typed, right or wrong, and at session start unlocks the
  # login keyring with it, or creates one with it if none exists. With a
  # fingerprint or face to fall back on, a mistyped password can then
  # decide the keyring's password: on nostrum it ended with a keyring
  # nobody could open (2026-12-30, docs/known-issues.md). Without the auth
  # rule only the session rule (auto_start) remains: the daemon starts
  # with no password, and the blank keyring needs none. If no keyring
  # exists, the first app to store a secret prompts for a new one: leave
  # it blank.
  security.pam.services.login.rules.auth.gnome_keyring.enable = lib.mkForce false;

  # Where GTK apps keep their settings (colour scheme, fonts).
  programs.dconf.enable = true;

  # Qt apps (KDE Connect and the like) take their style and palette from
  # qt5ct/qt6ct. Which palette is per-user: rik's points at Noctalia's
  # (noctalia.nix). A default, because Pollen sets the platform theme
  # itself (pollen.nix).
  qt = {
    enable = true;
    platformTheme = lib.mkDefault "qt5ct";
  };

  xdg.portal = {
    enable = true;
    # umbriel's portals.conf falls back to "gtk" for everything umbriel's
    # portal doesn't implement (FileChooser, Settings, OpenURI, ...), but
    # the umbriel module doesn't install it.
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
    # gtk has no Secret portal; gnome-keyring ships one.
    config.umbriel."org.freedesktop.impl.portal.Secret" = ["gnome-keyring"];
  };

  # Icon themes GTK apps fall back on; Adwaita also carries a cursor theme.
  environment.systemPackages = with pkgs; [
    adwaita-icon-theme
    hicolor-icon-theme
  ];

  # Fallback cursor for anything without one set. (The mkDefault/mkAfter
  # dates from COSMIC, which put "Cosmic" first at the same priority.)
  xdg.icons.fallbackCursorThemes = lib.mkDefault (lib.mkAfter ["Adwaita"]);
}
