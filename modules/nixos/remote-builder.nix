# modules/nixos/remote-builder.nix
#
# Offload builds to nostrum (NixOS since 2026-12-10, this repo), reached
# over Tailscale. datum's i7-8550U (4C/8T, 16 GB) is slow on anything uncached
# (e.g. noctalia, which builds from source now that its input follows our
# nixpkgs); nostrum's i7-1355U has 1.5x the threads and 4x the RAM.
# This only applies once datum is installed: nixos-install from the ISO
# neither offloads nor uses nix-settings.nix's caches (laptop-swap.md,
# phase 5, step 6).
#
# How the pieces fit:
# - The nix-daemon (root) opens the SSH connection, so it can't use rik's
#   1Password agent. It uses a dedicated passphrase-less key, kept in
#   secrets/datum.yaml as `nostrum-builder-ssh-key` (see
#   hosts/datum/secrets.nix).
# - On nostrum it logs in as the system user nixremote (this repo's
#   modules/nixos/build-host.nix), whose only accepted key is this one, with
#   `restrict,command=".../nix-daemon --stdio"`: all it can do is speak the
#   Nix daemon protocol -- no shell, no forwarding. nixremote is in
#   nostrum's trusted-users, which ssh-ng needs to build and import paths;
#   rik stays untrusted there. (Fedora nostrum used rik, until 2026-12-10.)
# - nostrum's host key (/etc/ssh/ssh_host_ed25519_key.pub there) is in the
#   system-wide /etc/ssh/ssh_known_hosts via programs.ssh.knownHosts, which
#   every ssh client reads: root's, for the nix-daemon, and the users', for
#   interactive logins. That is why buildMachines sets no publicHostKey; it
#   would only be a second, base64-encoded copy of the same key.
#
# When nostrum is unreachable (asleep on battery, datum off the tailnet), the
# connection fails after ConnectTimeout and Nix builds locally instead.
{config, ...}: {
  nix = {
    distributedBuilds = true;
    buildMachines = [
      {
        hostName = "nostrum.taildad098.ts.net";
        protocol = "ssh-ng";
        sshUser = "nixremote";
        sshKey = config.sops.secrets."nostrum-builder-ssh-key".path;
        system = "x86_64-linux";
        # nostrum is the daily driver: cap concurrent jobs from datum so a
        # daytime build leaves it usable. Each job still gets all its cores.
        maxJobs = 4;
        speedFactor = 4;
        # /dev/kvm is present on nostrum, so NixOS VM tests can run there.
        supportedFeatures = ["nixos-test" "benchmark" "big-parallel" "kvm"];
      }
    ];
    # Let nostrum download dependencies from cache.nixos.org itself instead
    # of datum uploading them over the tailnet.
    settings.builders-use-substitutes = true;
  };

  # See the header: one host key entry for both root and interactive ssh.
  programs.ssh.knownHosts.nostrum = {
    hostNames = ["nostrum.taildad098.ts.net" "nostrum" "100.108.234.98"];
    publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJSh2VFIV2hkDxZxyTs0BXot31nnCPyJlhDh/CMY7EpE";
  };

  # Fail over to local building quickly when nostrum is down. ssh's default
  # is the TCP timeout (minutes), which would stall every build in the
  # meantime.
  programs.ssh.extraConfig = ''
    Host nostrum.taildad098.ts.net
      ConnectTimeout 5
  '';
}
