# modules/nixos/tailscale-routes.nix
#
# Accept Tailscale's subnet routes away from home, refuse them at home
# (2026-12-27).
#
# `tailnet` and `pve2` advertise the home LAN, 192.168.5.0/24. Away from
# home a laptop needs that route to reach what isn't on the tailnet itself:
# pve, UniFi, and everything behind the proxy (*.gb.reubrik.net, whose split
# DNS server is 192.168.5.1). At home it does harm: Tailscale's routing table
# is consulted before the main one, so LAN traffic detours through the tunnel
# and replies to LAN hosts leave by the wrong interface (pve2 dropped off the
# LAN that way, 2026-10-03 in manage's homelab-log.md).
#
# "Home" means holding an IPv4 address in the LAN's range on any interface,
# so Wi-Fi and the USB Ethernet adapter both count. A foreign network that
# uses the same range also counts as home: the home LAN stays unreachable
# there. With no IPv4 default route the setting is left as it is.
#
# NetworkManager's dispatcher only starts the service; the service does the
# work, so it can wait for tailscaled at boot. A manual
# `tailscale set --accept-routes=...` lasts until the next network change.
# See what it did: journalctl -u tailscale-accept-routes
{
  config,
  pkgs,
  ...
}: let
  homeLan = "192.168.5.0/24";
  ip = "${pkgs.iproute2}/bin/ip";
  tailscale = "${config.services.tailscale.package}/bin/tailscale";
in {
  systemd.services.tailscale-accept-routes = {
    description = "Accept Tailscale subnet routes only away from home";
    after = ["tailscaled.service" "NetworkManager.service"];
    wantedBy = ["multi-user.target"];
    # One network change can fire several events in a row.
    startLimitIntervalSec = 0;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "tailscale-accept-routes" ''
        set -euo pipefail

        home=$(${ip} -4 -o addr show to ${homeLan})
        default=$(${ip} -4 route show default)

        if [ -n "$home" ]; then
          echo "On ${homeLan}: refusing subnet routes."
          ${tailscale} set --accept-routes=false
        elif [ -n "$default" ]; then
          echo "Away from ${homeLan}: accepting subnet routes."
          ${tailscale} set --accept-routes=true
        else
          echo "No IPv4 network: leaving accept-routes as it is."
        fi
      '';
    };
  };

  networking.networkmanager.dispatcherScripts = [
    {
      type = "basic";
      source = pkgs.writeShellScript "tailscale-accept-routes-hook" ''
        # $1 is the interface, $2 the event.
        [ "$1" = tailscale0 ] && exit 0
        case "$2" in
          up | down | dhcp4-change)
            ${config.systemd.package}/bin/systemctl restart --no-block tailscale-accept-routes.service
            ;;
        esac
      '';
    }
  ];
}
