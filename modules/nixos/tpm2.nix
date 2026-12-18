# modules/nixos/tpm2.nix
#
# Userspace access to the TPM (the discrete Nuvoton TPM 2.0). Without it,
# /dev/tpmrm0 is root:root 0600, and Claude Desktop logs "hardware key read
# failed (no_tpm) ... Permission denied" at every start, falling back to a
# software key.
#
# security.tpm2.enable creates the tss user and group, and its udev rules
# (applyUdevRules, on by default) make /dev/tpmrm0 (the kernel's resource
# manager) tss-group readable and writable; the raw /dev/tpm0 stays with
# the tss user. No abrmd daemon: the in-kernel resource manager is enough.
#
# This has nothing to do with the LUKS TPM2 + PIN unlock: that runs as
# root in the initrd (hosts/nostrum/disko-config.nix).
_: {
  security.tpm2.enable = true;

  users.users.rik.extraGroups = ["tss"];
}
