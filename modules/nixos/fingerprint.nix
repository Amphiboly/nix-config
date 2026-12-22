# modules/nixos/fingerprint.nix
#
# The ZBook's fingerprint reader: Synaptics, USB 06cb:00f0 (libfprint's
# `synaptics` driver; listed in nixpkgs' libfprint 1.94.100). Preferred over
# face auth because it takes a deliberate touch rather than just being in
# front of the camera (Rik, 2026-11-28).
#
# A match-on-sensor reader: the prints live on the sensor itself, and
# fprintd keeps only its index of them in /var/lib/fprint (preserved and
# backed up through local.stateDirectories, below). The index is only
# meaningful on this same reader. Prints enrolled under Fedora stay on the chip but
# nothing here knows them, so clear them before the wipe
# (`fprintd-delete rik` on Fedora) or expect to re-enroll over them:
#   fprintd-enroll -f right-index-finger
#   fprintd-verify
#
# Enabling fprintd turns on pam_fprintd in every PAM service by default
# (security.pam.services.<name>.fprintAuth), as `sufficient` ahead of the
# password, so sudo and polkit accept a finger. It waits for a touch before
# falling through to the password. Two exceptions, below: `login` and
# greetd.
#
# The only biometric on nostrum: Gaze (face) was dropped 2026-11-28, so no
# stack waits on a camera first.
{
  config,
  lib,
  ...
}: {
  services.fprintd.enable = true;

  local.stateDirectories = [
    {
      directory = "/var/lib/fprint";
      mode = "0700";
    }
  ];

  # The lock screen: Noctalia drives the reader itself, over fprintd's D-Bus
  # API ([lockscreen] fingerprint, on by default), so `login`, the PAM
  # service its lock screen runs (fixed at Noctalia's build time), has no
  # pam_fprintd. Noctalia expects that (lock_screen.cpp: the two "can't
  # share the sensor"). With both, Enter on the lock screen ran pam_fprintd
  # in noctalia-pam-helper, which Noctalia kills after 30 s; killed in
  # mid-scan, it left fprintd unable to close the sensor ("transfer timed
  # out", then "Device 06cb:00f0 is already open"), with no fingerprint
  # anywhere until `systemctl restart fprintd` (2026-12-17 and 2026-12-21).
  # Now: touch the reader on the lock screen, no Enter. Console logins use
  # `login` too and so take the password only.
  security.pam.services.login.fprintAuth = false;

  # The login screen: greetd's stack was `substack login` alone (nixpkgs'
  # greetd module sets useDefaultRules = false, so fprintAuth adds nothing
  # there). The finger has to come after the password, so that a typed
  # password is checked first: it logs in and unlocks the keyring
  # (pam_gnome_keyring only gets a password that way). An empty field
  # fails pam_unix and falls through to the touch. It can't simply follow
  # the substack: once the substack has failed, a later `sufficient` rule
  # can't rescue the login. So greetd's auth rules are login's own (copied
  # from its config, so they follow nixpkgs), with pam_fprintd after
  # pam_unix and before pam_deny. Only auth changes; account, password and
  # session still include login. settings are copied and not args: nixpkgs
  # adds a rule's settings to its args, so copying both would double them.
  # (12-22 morning, pam_fprintd went first: a typed password then sat
  # unread until a touch, and the keyring stayed locked.)
  security.pam.services.greetd.rules.auth = let
    login = config.security.pam.services.login.rules.auth;
    copy = _: r: {inherit (r) enable control modulePath order settings;};
  in
    lib.mkForce (lib.mapAttrs copy (lib.filterAttrs (_: r: r.enable) login)
      // {
        fprintd = {
          control = "sufficient";
          modulePath = "${config.services.fprintd.package}/lib/security/pam_fprintd.so";
          order = login.unix.order + 10;
        };
      });
}
