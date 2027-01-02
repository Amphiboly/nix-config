# modules/nixos/desktop/pollen.nix
#
# Pollen (github:noctalia-dev/pollen), the Noctalia team's integrated
# desktop, datum's since 2027-01-01. One repo and one version for what were
# separate projects here: the Umbriel compositor and its portal, the shell
# (in Noctalia's place), Settings, Luciole, a calculator, and the login and
# lock screen (in noctalia-greeter's and greetd's place). The per-user half
# is home/modules/desktop-integration/pollen.nix. No release yet.
#
# Follows upstream's docs/install-nixos.md: nixpkgs' programs.umbriel with
# Pollen's packages. Don't import the umbriel input's NixOS module beside
# this; it disables nixpkgs' one.
#
# The login screen is the part upstream has no NixOS module for and calls
# experimental. `pollen-login` is the display manager: it runs as root on
# tty1, shows pollen-greeter in a private Umbriel under the `greeter`
# account, and starts the chosen session on a second VT. What it needs is
# from greeter/README.md ("Prepare the target system", "Package a login
# service") and packaging/arch. If it fails: Ctrl+Alt+F3 for a console
# login, `journalctl -b -u pollen-login`, or boot the previous generation.
{
  config,
  inputs,
  lib,
  pkgs,
  utils,
  ...
}: let
  packages = inputs.pollen.packages.${pkgs.stdenv.hostPlatform.system};

  greeterHome = "/var/lib/pollen-greeter";

  # Upstream's package holds the lock screen only; these flags add
  # pollen-login, its systemd unit and the tmpfiles rule for greeterHome.
  # pam_service is the lock screen's stack (below).
  greeter = packages.pollen-greeter.overrideAttrs (old: {
    mesonFlags =
      old.mesonFlags
      ++ [
        "-Dgreeter_init=systemd"
        "-Dgreeter_service_dir=${placeholder "out"}/lib/systemd/system"
        "-Dgreeter_dependencies=dbus.service"
        "-Dgreeter_user=greeter"
        "-Dgreeter_state_dir=${greeterHome}"
        "-Dgreeter_umbriel=${lib.getExe packages.umbriel}"
        "-Dpam_service=pollen-unlock"
      ];
  });

  # PAM stacks that are another service's, as nixpkgs writes greetd's.
  fromLogin = control:
    utils.pam.autoOrderRules [
      {
        name = "login";
        inherit control;
        modulePath = "login";
      }
    ];
  pamModule = name: "${config.security.pam.package}/lib/security/${name}.so";
  always = module:
    utils.pam.autoOrderRules [
      {
        name = lib.removePrefix "pam_" module;
        control = "required";
        modulePath = pamModule module;
      }
    ];

  # Auth for both of Pollen's own screens: login's rules, with Gaze moved
  # from before the password to after it. Pollen starts PAM as soon as either
  # screen appears, so with Gaze first a lock would open again at once in
  # front of whoever locked it, and a logout would log straight back in.
  # This way a typed password works with no camera; for the face, press Enter
  # on the empty field, then look (nostrum's login screen does the same with
  # the fingerprint, fingerprint.nix). The rules are copied from login's, so
  # they follow nixpkgs; settings and not args, which nixpkgs derives from
  # them.
  #
  # `local`: run by root, pam_gaze only serves services it knows to be local,
  # and silently skips the rest. pollen-login isn't on its list, so without
  # this the login screen never looked (2027-01-01). The lock screen runs as
  # rik and doesn't need it.
  passwordThenFace = let
    login = lib.filterAttrs (_: r: r.enable) config.security.pam.services.login.rules.auth;
    copy = r: {inherit (r) enable control modulePath order settings;};
  in
    lib.mapAttrs (_: copy) login
    // lib.optionalAttrs (login ? gaze) {
      gaze =
        copy login.gaze
        // {
          order = login.unix.order + 10;
          settings = login.gaze.settings // {local = true;};
        };
    };
in {
  programs.umbriel = {
    enable = true;
    package = packages.umbriel;
    portalPackage = packages.xdg-desktop-portal-umbriel;
  };

  environment.systemPackages = [
    packages.pollen-session
    packages.pollen-desktop
    packages.pollen-settings
    packages.pollen-calc
    packages.luciole
    greeter # the lock screen: Umbriel starts pollen-greeter from PATH
  ];

  # pollen-login only looks for sessions in the system profile.
  environment.pathsToLink = ["/share/wayland-sessions"];

  services = {
    displayManager = {
      enable = true;
      sessionPackages = [packages.pollen-session];
    };
    # The helper behind Settings -> Login Screen -> Match desktop
    # appearance, started on demand.
    dbus.packages = [greeter];
  };

  # The session's desktop name is pollen:umbriel, so the portal frontend
  # reads pollen-portals.conf first. This is the packaged one plus
  # gnome-keyring for secrets, which neither umbriel nor gtk provides (see
  # shared-services.nix). luciole does the Open/Save dialogs.
  xdg.portal = {
    extraPortals = [
      packages.pollen-desktop
      packages.luciole
    ];
    config.pollen = {
      default = ["umbriel" "gtk"];
      "org.freedesktop.impl.portal.FileChooser" = ["luciole" "gtk"];
      "org.freedesktop.impl.portal.Settings" = ["gtk" "pollen"];
      "org.freedesktop.impl.portal.Secret" = ["gnome-keyring"];
    };
  };

  # Pollen sets QT_QPA_PLATFORMTHEME itself and leaves it alone if it is
  # already set.
  qt.platformTheme = null;

  # ---- Login screen -------------------------------------------------------
  systemd = {
    packages = [
      packages.pollen-session
      greeter
    ];
    tmpfiles.packages = [greeter];

    services = {
      pollen-login = {
        # NixOS ignores the unit's own [Install] section.
        aliases = ["display-manager.service"];
        wantedBy = ["graphical.target"];
        # Stopping it ends the desktop session.
        restartIfChanged = false;
      };
      # tty1 is the login screen's; no getty on it.
      "autovt@tty1".enable = false;
    };
    defaultUnit = "graphical.target";
  };

  users = {
    users.greeter = {
      isSystemUser = true;
      group = "greeter";
      home = greeterHome;
    };
    groups.greeter = {};
  };

  # The look and display layout Settings shares with the login screen.
  # greeterHome isn't kept: it holds only the last session chosen, and
  # Pollen is the default.
  local.stateDirectories = [{directory = "/var/lib/pollen-login-appearance";}];

  security.pam.services = {
    # Signing in.
    pollen-login = {
      useDefaultRules = false;
      rules = {
        auth = passwordThenFace;
        account = fromLogin "include";
        password = fromLogin "substack";
        session = fromLogin "include";
      };
    };

    # The login screen's own session, for the greeter account. It is never
    # asked for a password. From packaging/arch/pollen-login-greeter.pam.
    pollen-login-greeter = {
      useDefaultRules = false;
      rules = {
        auth = always "pam_permit";
        account = always "pam_permit";
        password = always "pam_deny";
        session = utils.pam.autoOrderRules [
          {
            name = "env";
            control = "required";
            modulePath = pamModule "pam_env";
            settings = {
              conffile = "/etc/pam/environment";
              readenv = 0;
            };
          }
          {
            name = "unix";
            control = "required";
            modulePath = pamModule "pam_unix";
          }
          {
            name = "systemd";
            control = "required";
            modulePath = "${config.systemd.package}/lib/security/pam_systemd.so";
          }
        ];
      };
    };

    # The lock screen. Not `login`, upstream's default, which has Gaze first.
    pollen-unlock = {
      useDefaultRules = false;
      rules = {
        auth = passwordThenFace;
        account = fromLogin "include";
        password = fromLogin "substack";
        session = fromLogin "include";
      };
    };
  };
}
