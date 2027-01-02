# home/modules/desktop-integration/noctalia.nix
#
# Noctalia (github:noctalia-dev/noctalia): the desktop shell (bar, launcher,
# control center, notifications, lock screen, wallpaper) that pairs with the
# Umbriel compositor enabled in modules/nixos/desktop/umbriel.nix. Its
# settings come from assets/rik/noctalia.toml. Noctalia's own settings UI
# is still the right place for further tweaks; re-export from there and
# drop the result back into that file to update this baseline.
#
# This is per-user rather than system-wide, matching this repo's split
# between system privileges and Home Manager config -- Noctalia starts via
# this systemd user service, bound to Umbriel's session target (see below).
#
# The rest of this file wires up the app templates listed in the asset's
# [theme.templates], for apps that have no module of their own here. Apps
# that do are wired in their own files: kitty.nix, helix.nix,
# starship.nix, zsh.nix (fzf), zen.nix, umbriel.nix.
# btop, yazi, bat and Thunderbird need nothing: their configs are writable,
# so Noctalia's hooks select the theme themselves. Neither do KDE apps
# (kcolorscheme): Noctalia writes the colours into ~/.config/kdeglobals,
# itself writable, and signals running KDE apps to reload. Claude Code needs the
# theme picked once, by hand, with /theme.
{
  config,
  inputs,
  lib,
  osConfig,
  pkgs,
  ...
}: {
  local.shell.name = "noctalia"; # shell.nix

  programs.noctalia = {
    enable = true;
    systemd.enable = true;

    # home-manager's own programs.noctalia module (added 2026-08) defaults
    # `package` to `pkgs.noctalia`. That name doesn't exist in plain
    # nixpkgs -- it only appears if something adds it via overlay -- and an
    # overlay build (`final.callPackage ./nix/package.nix {}`, see
    # noctalia's flake.nix) compiles against *our* stacked pkgs (NUR +
    # whatever else). Pointing straight at the flake's own
    # `packages.default` instead builds on noctalia's own pinned nixpkgs,
    # the exact derivation upstream CI pushes to noctalia.cachix.org, so it
    # downloads rather than compiles. Keep hosts/nostrum's nixpkgs.overlays
    # free of noctalia's overlay -- reintroducing it would just leave a
    # second, differently built `pkgs.noctalia` sitting there for someone to
    # reach for by accident.
    package = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;

    # The asset is parsed and its font replaced by theme.font.gui
    # (theme/fonts.nix), so the GUI font is set in one place next to the
    # terminal font. The asset carries no font_family; if a re-export from
    # Noctalia's settings brings one back, this still wins. A font chosen in
    # Noctalia's own Settings at runtime lands in
    # ~/.local/state/noctalia/settings.toml, which overrides both.
    #
    # The values that name the machine (the nix-monitor update button, the
    # nix-status widget's flake) come from the system config (local.repo and
    # the host name), not the asset, so the asset is the same for datum and
    # nostrum and can't carry one host's paths to the other (a cherry-pick
    # between the two old repos did, on 2026-12-10, through a re-export on nostrum whose live
    # settings came from datum's home). A re-export brings them back into the
    # asset; delete them there again, though these win either way.
    #
    # theme.pure_black_dark is per machine too, set in hosts/<name>/home.nix
    # (OLED panels only), so it's dropped from the asset as it's read: a
    # re-export that brings it back (2026-12-31) would otherwise clash with
    # one host's value and fail that host's build, and with it the nightly.
    # (Widget positions need no such treatment: Noctalia rescales them to
    # each output's logical size by itself.)
    settings = let
      host = osConfig.networking.hostName;
      flakeDir = osConfig.local.repo;
      asset = builtins.fromTOML (builtins.readFile ../../../assets/rik/noctalia.toml);
    in
      lib.recursiveUpdate
      (asset // {theme = removeAttrs (asset.theme or {}) ["pure_black_dark"];})
      ({
          shell.font_family = config.theme.font.gui;
          theme.templates.user = config.local.shell.templates;
        }
        # The nix widgets need the repo; on a host without one (local.repo
        # null) they keep their own defaults.
        // lib.optionalAttrs (flakeDir != null) {
          plugin_settings."avivbintangaringga/nix-monitor".update_command = "cd ${flakeDir}/ && ./deploy.sh";
          plugin_settings."mindnbytes/nix-status" = {
            flake_dir = flakeDir;
            nixos_configuration = host;
          };
        });
  };

  # The shell loads the system's Mesa, so noctalia's glibc must not be older
  # than ours (the 2026-09-29 "eglGetDisplay failed" breakage; see the
  # comment on the noctalia input in flake.nix). A stale upstream pin fails
  # evaluation here, and with it the nightly build, instead of the session.
  assertions = let
    theirGlibc = inputs.noctalia.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.glibc.version;
  in [
    {
      assertion = lib.versionAtLeast theirGlibc pkgs.glibc.version;
      message = ''
        noctalia's pinned nixpkgs has glibc ${theirGlibc}, older than ours
        (${pkgs.glibc.version}); the shell would fail to load the system's
        Mesa ("eglGetDisplay failed"). Wait for upstream to bump its nixpkgs
        (checked hourly), then update the noctalia input again.
      '';
    }
  ];

  # The module hangs the unit off graphical-session.target, which every
  # systemd-aware session reaches, so while COSMIC was here (until
  # 2026-11-03) Noctalia's bar and panels came up on top of COSMIC's own,
  # and any other session would get them too. Umbriel ships
  # umbriel-session.target (BindsTo graphical-session.target, started only
  # by start-umbriel), so binding to that instead confines Noctalia to
  # Umbriel sessions. mkForce because the module sets these as lists, which
  # would otherwise merge with ours rather than replace them; the module has
  # no `systemd.target` option to do this more politely.
  systemd.user.services.noctalia = {
    Unit = {
      After = lib.mkForce ["umbriel-session.target"];
      PartOf = lib.mkForce ["umbriel-session.target"];
    };
    Install.WantedBy = lib.mkForce ["umbriel-session.target"];

    # LibreOffice: the template's hook packs the colours into an .oxt
    # extension and installs it with unopkg (skipped while LibreOffice runs;
    # close it and re-render the theme). The hook needs python3 and zip,
    # which aren't on the user PATH the service inherits, so the service
    # starts noctalia with them prepended. Hooks run as children of noctalia
    # and inherit its PATH.
    #
    # Plugin daemons are children too. The Global Menu community plugin
    # (amancode22/global-menu) runs a bare `python3 globalmenu_daemon.py`
    # that imports dbus, gi and treelib, so the python here carries them;
    # without them the daemon dies at import and noctalia respawns it every
    # ~24 s with no widget ever showing. wtype is its optional keystroke
    # backend for shortcut menus. Umbriel provides the
    # wlr-foreign-toplevel protocol it tracks windows with.
    Service.ExecStart = lib.mkForce (
      toString (pkgs.writeShellScript "noctalia-with-hook-tools" ''
        export PATH=${lib.makeBinPath [
          (pkgs.python3.withPackages (ps: [ps.dbus-python ps.pygobject3 ps.treelib]))
          pkgs.zip
          pkgs.wtype
        ]}''${PATH:+:$PATH}
        exec ${lib.getExe config.programs.noctalia.package} "$@"
      '')
    );
  };

  # glow: the template renders ~/.config/glow/noctalia.json. Glow 3 doesn't
  # expand ~ or $VARS in a style path from its config file, so the README
  # has the absolute path set through the environment.
  home.sessionVariables.GLOW_STYLE = "${config.xdg.configHome}/glow/noctalia.json";

  # zathura: the template renders noctaliarc next to zathurarc and only
  # runs (requires_path) once ~/.config/zathura exists; its hook then
  # re-sources running instances over D-Bus. zathura loads it only if
  # zathurarc includes it.
  #
  # Qt Widgets apps: the template renders
  # colors/noctalia.conf under both ~/.config/qt5ct and qt6ct, but has no
  # hook to select it, and qt{5,6}ct only use a palette that
  # color_scheme_path names. So both confs are managed here. They're
  # read-only as a result, and the qt5ct/qt6ct GUIs can't save; nothing
  # was set through them anyway. qt.enable and QT_QPA_PLATFORMTHEME come
  # from modules/nixos/desktop/shared-services.nix. Qt apps read the
  # palette at startup, so restart them after a theme change. Kirigami
  # apps such as KDE Connect ignore this palette: their style
  # (qqc2-desktop-style) reads KColorScheme, i.e. kdeglobals, which the
  # kcolorscheme template covers.
  xdg.configFile = let
    qtct = dir: {
      text = ''
        [Appearance]
        color_scheme_path=${config.xdg.configHome}/${dir}/colors/noctalia.conf
        custom_palette=true
        standard_dialogs=xdgdesktopportal
      '';
    };
  in {
    "zathura/zathurarc".text = ''
      include noctaliarc
    '';
    "qt5ct/qt5ct.conf" = qtct "qt5ct";
    "qt6ct/qt6ct.conf" = qtct "qt6ct";
  };
}
