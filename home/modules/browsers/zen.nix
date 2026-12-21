# home/modules/browsers/zen.nix
#   by Chat 2026-08-28
#   based on firefox.nix
#
# Colours of Zen's own interface and internal pages come from Noctalia's
# zen-browser community template, which renders two stylesheets (each with
# light and dark palettes, picked by prefers-color-scheme) into
# ~/.cache/noctalia/zen-browser/. Its hook would add the @imports to the
# profile and enable the stylesheets pref in user.js, but user.js is a
# read-only Home Manager link, so the hook stops there; the imports and the
# pref are set here instead. Zen reads them at startup, so restart it after
# a palette change.
{
  config,
  inputs,
  pkgs,
  ...
}: let
  noctaliaCss = "${config.xdg.cacheHome}/noctalia/zen-browser";
in {
  imports = [
    # Import the home-manager module natively provided by the flake
    inputs.zen-browser.homeModules.default
  ];

  programs.zen-browser = {
    enable = true;

    # No `package =` here. homeModules.default is the beta track, and the
    # module builds its own package from `beta-unwrapped`, baking `policies`
    # into it. Setting the flake's prebuilt `.beta` (already wrapped) replaced
    # that, and home-manager warned that 'policies', 'pkcs11Modules' and
    # 'configPath' would be dropped. For another track import
    # homeModules.twilight instead, or set `unwrappedPackage`.

    # Default browser: the zen module maps http(s), html, xhtml, mailto,
    # about:, json and text/plain to zen-beta.desktop (all mkDefault, so
    # xdg.nix keeps text/plain on vim) and sets BROWSER=zen-beta.
    setAsDefaultBrowser = true;

    profiles.default = {
      id = 0;
      name = "Default";
      isDefault = true;

      # The @import has to stay first. Below it, the interface font: Lilex
      # at Medium weight like Noctalia (assets/rik/noctalia.toml), but as
      # the whole family with weight 500 rather than the "Lilex Nerd Font
      # Medium" face, so bold text gets Lilex's real Bold instead of a
      # faked one. The weight is inherited from :root, so Zen's own bold
      # rules still win; menus, panels and form controls take the system
      # font instead of inheriting, so they get it again, without
      # !important so a bold default menu item stays bold. Same rules as
      # Thunderbird's userChrome.css, which is not managed here.
      userChrome = ''
        @import "${noctaliaCss}/zen-userChrome.css";

        * {
          font-family: "Lilex Nerd Font", sans-serif !important;
        }
        :root {
          font-size: 11pt !important;
          font-weight: 500 !important;
        }
        menupopup, panel, tooltip, menu, menuitem, menulist,
        button, input, select, textarea {
          font-weight: 500;
        }
      '';
      userContent = ''
        @import "${noctaliaCss}/zen-userContent.css";
      '';

      settings = {
        "browser.aboutwelcome.enabled" = false;
        "signon.rememberSignons" = false;
        "privacy.resistFingerprinting" = true;
        "extensions.autoDisableScope" = 0;

        # Lets Zen load userChrome.css / userContent.css at all.
        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;

        "browser.startup.homepage" = "https://nixos.org";

        "identity.fxaccounts.enabled" = true;
        "services.sync.engine.bookmarks" = true;
        "services.sync.engine.prefs" = true;

        # True Compact Mode: Tells Zen to reduce paddings around the sidebar and tabs
        "browser.uidensity" = 1; # 0 = Normal, 1 = Compact, 2 = Touch UI

        # Workspace and Sidebar Mechanics
        "zen.view.compact-sidebar" = true; # Keeps the vertical sidebar narrow/icon-only by default
        "zen.view.hover-sidebar" = false; # Set to true if you want the sidebar 100% hidden until mouse hover
        "zen.workspaces.show-workspace-indicator" = true; # Keeps a subtle visual cue for your active context

        # Tab Behavior adjustments
        "browser.tabs.closeWindowWithLastTab" = false; # Prevent Zen from completely crashing out if you close the last active tab
        "browser.tabs.loadInBackground" = true; # Prevent links you click from stealing focus away from your active view
      };

      search = {
        force = true; # Force true ensures these clean target templates overwrite any broken database entries
        default = "ddg";

        engines = {
          "NixOS Packages" = {
            urls = [{template = "https://search.nixos.org/packages?query={searchTerms}";}];
            icon = "https://nixos.org";
            definedAliases = ["@np"];
          };
          "NixOS Options" = {
            urls = [{template = "https://search.nixos.org/options?query={searchTerms}";}];
            icon = "https://nixos.org";
            definedAliases = ["@no"];
          };
          "GitHub" = {
            urls = [{template = "https://github.com{searchTerms}&type=repositories";}];
            icon = "https://github.com";
            definedAliases = ["@gh"];
          };
        };
      };

      bookmarks = {};

      extensions = {
        force = true;
        packages = with pkgs.nur.repos.rycee.firefox-addons; [
          ghostery
          onepassword-password-manager # Cleaner setup without Sidebery
        ];
      };
    };
  };
}
