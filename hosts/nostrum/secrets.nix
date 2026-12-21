# hosts/nostrum/secrets.nix
#
# Secrets only nostrum uses, from secrets/nostrum.yaml. The shared ones, and
# the sops settings themselves, are in modules/nixos/secrets.nix.
_: let
  sopsFile = ../../secrets/nostrum.yaml;
in {
  sops.secrets = {
    # nostrum's own login passwords (users/rik.nix, users/root.nix). Needed
    # before the users exist, so sops-nix decrypts them earlier.
    "rik-password-hash" = {
      inherit sopsFile;
      neededForUsers = true;
    };
    "root-password-hash" = {
      inherit sopsFile;
      neededForUsers = true;
    };

    # Root's key for deploying datum (deploy-host.nix; datum accepts it in
    # deploy-target.nix). Root-only: the deploy runs ssh as root.
    "datum-deploy-ssh-key" = {
      inherit sopsFile;
      owner = "root";
      mode = "0400";
    };

    # Syncthing identity (1Password "Syncthing - nostrum", device ID
    # YC3LO7V-…). The device ID is derived from the cert, so pinning it keeps
    # nostrum's ID across reinstalls. Wired into Home Manager in ../common.nix.
    "syncthing-nostrum-cert" = {
      inherit sopsFile;
      owner = "rik";
    };
    "syncthing-nostrum-key" = {
      inherit sopsFile;
      owner = "rik";
    };
  };
}
