# home/modules/desktop-integration/rdp-nostrum11.nix
#
# A profile and launcher for nostrum's Windows 11 guest (libvirt domain
# win11, computer name nostrum11; windows-vm.md in the manage repo), for
# sdl-freerdp (sdl-freerdp.nix, which also has the hotkeys). The name
# resolves through nss-libvirt (virtualisation.nix) to its address on
# libvirt's NAT network. The guest isn't started with the laptop: start it
# in virt-manager first. The user is the guest's local profile name, the
# password the Microsoft account's. Imported by hosts/nostrum/home.nix
# only: the guest lives on nostrum. Split out of the old
# sdl-freerdp-rik.nix on 2026-12-21.
{
  config,
  lib,
  ...
}: let
  profileDir = "${config.xdg.configHome}/freerdp";
in {
  # Self-signed certificate on the guest, accepted on first connect.
  xdg.configFile."freerdp/nostrum11.rdp".text = ''
    full address:s:nostrum11
    username:s:rik
    dynamic resolution:i:1
    redirectclipboard:i:1
    desktopscalefactor:i:100
  '';

  xdg.desktopEntries.nostrum11 = {
    name = "nostrum11";
    genericName = "Remote Desktop";
    # Host folders as drives in the guest ("docs on nostrum" etc. under
    # This PC). Given on the command line, as tested on datum
    # 2026-12-16; options after the .rdp file add to it.
    exec = lib.concatStringsSep " " [
      "sdl-freerdp-new-workspace ${profileDir}/nostrum11.rdp"
      "/drive:docs,${config.home.homeDirectory}/Documents"
      "/drive:projects,${config.home.homeDirectory}/Projects"
      # Guest sound to nostrum: Windows' "Remote Audio" device exists only
      # when the client asks for it. The guest's own ich9 card plays to
      # SPICE, not RDP. Tested 2026-12-22.
      "/sound"
      # No RDP graphics pipeline: with it, Quicken's menu bar showed only
      # File and Help until Alt+E forced a redraw (the SPICE console was
      # fine). Tested 2026-12-16; costs bandwidth, which is local here.
      "-gfx"
    ];
    icon = "computer";
    categories = ["Network" "RemoteAccess"];
  };
}
