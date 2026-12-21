# modules/nixos/deploy-target.nix
#
# This host is deployed from nostrum (deploy-host.nix there): nostrum's
# root copies a built system here over SSH and activates it as root.
# Imported by datum (decided 2026-12-21; merge plan, phase 4, decision 2).
#
# Root accepts exactly one key, and only:
#   - from nostrum's tailnet addresses (from=). sshd listens on the tailnet
#     only anyway (ssh.nix; tailscale0 is the trusted interface);
#   - with `restrict`: no port, agent or X11 forwarding, no pty. Plain
#     commands and `nix copy` over ssh-ng still work, and those are all a
#     deploy needs.
# The private half is a root-only sops secret on nostrum
# (datum-deploy-ssh-key in secrets/nostrum.yaml).
#
# If nostrum's tailnet addresses ever change (`tailscale ip` there), update
# the from= list, or deploys are refused.
{lib, ...}: let
  nostrumTailnet = ["100.108.234.98" "fd7a:115c:a1e0::8501:eabf"];
  deployKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIzHzG1+/DFofQFhnQey6b3plvTiU4iC1M2VUPtNvRGR nostrum-deploy";
in {
  users.users.root.openssh.authorizedKeys.keys = [
    ''from="${lib.concatStringsSep "," nostrumTailnet}",restrict ${deployKey}''
  ];

  # ssh.nix shuts root out entirely ("no", AllowUsers rik). Here root may
  # log in, by key only, and the authorized key above is the only one.
  services.openssh.settings = {
    PermitRootLogin = lib.mkForce "prohibit-password";
    AllowUsers = ["root"];
  };
}
