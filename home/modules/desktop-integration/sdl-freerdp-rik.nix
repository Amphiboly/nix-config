# home/modules/desktop-integration/sdl-freerdp-rik.nix
#
# Hotkeys for sdl-freerdp (the SDL3 FreeRDP client). It has no floatbar —
# /floatbar is parsed by the shared FreeRDP cmdline code but ignored by the
# SDL client — so window control is keyboard-only. Every hotkey is
# SDL_KeyModMask + one key; options and their defaults are listed under
# CONFIGURATION FILE in sdl-freerdp(1).
#
# Also a connection profile and launcher for 5CD-RACK. The name resolves
# through Tailscale MagicDNS; RDP to its LAN address is firewalled.
#
# On nostrum only, a profile and launcher for its Windows 11 guest
# (libvirt domain win11, computer name nostrum11; windows-vm.md in the
# manage repo). The name resolves through nss-libvirt (virtualisation.nix)
# to its address on libvirt's NAT network. The guest isn't started with the
# laptop: start it in virt-manager first. The user is the guest's local
# profile name, the password the Microsoft account's.
{
  config,
  lib,
  osConfig,
  ...
}: let
  profileDir = "${config.xdg.configHome}/freerdp";
  hasGuest = osConfig.networking.hostName == "nostrum";
in {
  xdg.configFile = lib.mkMerge [
    {
      "freerdp/sdl-freerdp.json".text = builtins.toJSON {
        # Default is Right Shift alone.
        SDL_KeyModMask = ["KMOD_LCTRL" "KMOD_LALT"];
        # Default D. Left at their defaults: Return (fullscreen), M (minimize),
        # R (resizeable), G (keyboard/mouse grab).
        SDL_Disconnect = "SDL_SCANCODE_Q";
      };

      # No password stored; sdl-freerdp prompts for it.
      "freerdp/5cd-rack.rdp".text = ''
        full address:s:5CD-RACK
        username:s:5CD-RACK\5CD
        dynamic resolution:i:1
        redirectclipboard:i:1
        desktopscalefactor:i:100
      '';
    }
    (lib.mkIf hasGuest {
      # Self-signed certificate on the guest, accepted on first connect.
      "freerdp/nostrum11.rdp".text = ''
        full address:s:nostrum11
        username:s:rik
        dynamic resolution:i:1
        redirectclipboard:i:1
        desktopscalefactor:i:100
      '';
    })
  ];

  xdg.desktopEntries = lib.mkMerge [
    {
      "5cd-rack" = {
        name = "5CD-RACK";
        genericName = "Remote Desktop";
        # Wrapper from sdl-freerdp.nix: opens on an empty workspace.
        exec = "sdl-freerdp-new-workspace ${profileDir}/5cd-rack.rdp";
        icon = "network-server";
        categories = ["Network" "RemoteAccess"];
      };
    }
    (lib.mkIf hasGuest {
      nostrum11 = {
        name = "nostrum11";
        genericName = "Remote Desktop";
        # Host folders as drives in the guest ("docs on nostrum" etc. under
        # This PC). Given on the command line, as tested on datum
        # 2026-12-16; options after the .rdp file add to it.
        exec = lib.concatStringsSep " " [
          "sdl-freerdp-new-workspace ${profileDir}/nostrum11.rdp"
          "/drive:docs,${config.home.homeDirectory}/Documents"
          "/drive:projects,${config.home.homeDirectory}/Projects"
          # No RDP graphics pipeline: with it, Quicken's menu bar showed only
          # File and Help until Alt+E forced a redraw (the SPICE console was
          # fine). Tested 2026-12-16; costs bandwidth, which is local here.
          "-gfx"
        ];
        icon = "computer";
        categories = ["Network" "RemoteAccess"];
      };
    })
  ];
}
