# modules/nixos/virtualisation.nix
#
# libvirt/QEMU for a Windows 11 Pro guest (Quicken, Word, Excel). Added
# 2026-12-15; tried on datum first, the real guest is on nostrum.
#
# - Windows 11 wants UEFI with Secure Boot and a TPM 2.0; swtpm emulates
#   the TPM, its state under /var/lib/libvirt/swtpm/<uuid>.
# - Firmware: the NixOS module gives libvirt only the firmware descriptors
#   of virtualisation.libvirtd.qemu.package (/var/lib/qemu/firmware, files
#   linked in /run/libvirt/nix-ovmf). QEMU's own edk2 builds have Secure
#   Boot but no variable store with Microsoft's keys, so a guest got Secure
#   Boot firmware with nothing enrolled (setup mode; Windows says Secure
#   Boot is off). Found on datum's test guest 2026-12-16. qemuWithMsKeys
#   below is QEMU plus nixpkgs' OVMFFull with Microsoft's keys enrolled and
#   its descriptor, named 40-… so libvirt prefers it over QEMU's 50-/60-…
#   for every UEFI guest; virt-manager's Windows 11 defaults then come out
#   with `enrolled-keys` yes.
# - Windows licence: the laptop's OEM key is in the ACPI MSDM table. A
#   copy readable by QEMU is put at /var/lib/libvirt/MSDM.bin at each boot,
#   and the domain XML hands it to the guest with
#     <os> ... <acpi><table type="msdm">/var/lib/libvirt/MSDM.bin</table></acpi>
#   (libvirt has had the msdm table type natively since 11.x; 12.8 here).
#   Setup then reads the key and installs Pro, as on the bare laptop. Only
#   nostrum's guest uses it; datum's test guest stays unactivated.
# - Viewing: SPICE (virt-manager's console, or remote-viewer) for setup and
#   the console; RDP (sdl-freerdp, remote-desktop.nix) for daily use.
# - Guest drivers: virtio-win as an ISO at /etc/libvirt-iso/virtio-win.iso.
#   Its virtio-win-guest-tools.exe installs the virtio drivers, the QEMU
#   guest agent and the SPICE agent (clipboard, resizing) in one go.
# - Files: a host directory shared with virtiofs (below), or RDP's drive
#   redirection (sdl-freerdp /drive:name,path). Quicken's data file stays
#   inside the guest.
#
# Impermanence: all of /var/lib/libvirt is preserved (domain XML, NVRAM,
# TPM state; losing the TPM state loses BitLocker keys and Windows Hello).
# The disk images get a nested subvolume of their own in /persist, with
# copy-on-write off: btrbk's hourly snapshots of @persist (and so rustic,
# which backs up from them) stop at a nested subvolume, so a 100+ GB image
# that changes constantly isn't snapshotted or uploaded. Back the image up
# on purpose instead (the guest shut down), and keep data on the host.
# /var/lib/swtpm-localca (the CA that signs a new TPM's certificate) isn't
# preserved: it's only used when a TPM is created, and gets recreated.
{
  config,
  lib,
  pkgs,
  ...
}: let
  virtioWinIso =
    pkgs.runCommand "virtio-win-${pkgs.virtio-win.version}.iso" {
      nativeBuildInputs = [pkgs.xorriso];
    } ''
      xorriso -as mkisofs -quiet -J -R -V virtio-win -o $out ${pkgs.virtio-win}
    '';

  # See "Firmware" in the header. A symlinkJoin, so the QEMU binaries are
  # unchanged (no rebuild); the descriptor points into $out, which the
  # module rewrites to /run/libvirt/nix-ovmf like QEMU's own.
  ovmfMs = pkgs.OVMFFull.fd;
  qemuWithMsKeys = pkgs.symlinkJoin {
    name = "qemu-ms-keys-${pkgs.qemu.version}";
    inherit (pkgs.qemu) version;
    paths = [pkgs.qemu];
    nativeBuildInputs = [pkgs.jq];
    postBuild = ''
      # QEMU's own descriptors name the qemu store path; the module expects
      # every one to name this package's, so rewrite them to $out.
      for f in $out/share/qemu/firmware/*.json; do
        t=$(readlink -f "$f"); rm "$f"
        sed "s|${pkgs.qemu}/|$out/|g" "$t" > "$f"
      done
      ln -s ${ovmfMs}/FV/OVMF_CODE.fd $out/share/qemu/ovmf-x86_64-ms-code.fd
      ln -s ${ovmfMs}/FV/OVMF_VARS.ms.fd $out/share/qemu/ovmf-x86_64-ms-vars.fd
      jq --arg code $out/share/qemu/ovmf-x86_64-ms-code.fd \
         --arg vars $out/share/qemu/ovmf-x86_64-ms-vars.fd \
         '.mapping.executable.filename = $code
          | .mapping."nvram-template".filename = $vars' \
         ${ovmfMs}/share/qemu/firmware/40-edk2-x86_64-sb-enrolled.json \
         > $out/share/qemu/firmware/40-ovmf-x86_64-ms-keys.json
    '';
  };
in {
  virtualisation.libvirtd = {
    enable = true;
    qemu.package = qemuWithMsKeys;
    # No guest starts with the laptop: an idle Windows still costs battery.
    onBoot = "ignore";
    onShutdown = "shutdown";
    qemu.swtpm.enable = true;
    # virtiofsd: a host directory as a drive in the guest (needs WinFsp and
    # the virtio-fs service from virtio-win-guest-tools in Windows).
    qemu.vhostUserPackages = [pkgs.virtiofsd];
    # nss-libvirt: the host resolves a guest on the NAT network by the
    # hostname it sent with its DHCP request (nostrum11), from the leases
    # in /var/lib/libvirt/dnsmasq. Used by the RDP launcher.
    nss.enable = true;
  };

  # USB sticks and the like into the guest from the SPICE viewer.
  virtualisation.spiceUSBRedirection.enable = true;

  programs.virt-manager.enable = true;
  environment.systemPackages = [pkgs.virt-viewer]; # remote-viewer

  users.users.rik.extraGroups = ["libvirtd"];

  environment.etc."libvirt-iso/virtio-win.iso".source = virtioWinIso;

  # The OEM key, for the guest (see the header). 0440 root:qemu-libvirtd,
  # the user QEMU runs as. Before libvirtd, so a guest can start at once.
  systemd.services.libvirt-msdm = {
    description = "Copy the ACPI MSDM table (Windows OEM key) for libvirt guests";
    wantedBy = ["libvirtd.service"];
    before = ["libvirtd.service"];
    unitConfig.ConditionPathExists = "/sys/firmware/acpi/tables/MSDM";
    serviceConfig.Type = "oneshot";
    script = ''
      install -D -m 0440 -o root -g qemu-libvirtd \
        /sys/firmware/acpi/tables/MSDM /var/lib/libvirt/MSDM.bin
    '';
  };

  preservation.preserveAt."/persist".directories = [
    {
      directory = "/var/lib/libvirt";
      mode = "0755";
    }
  ];

  # The images' own subvolume (see the header). `v` makes a subvolume (a
  # plain directory if it already exists), `h +C` turns copy-on-write off
  # for files created in it from then on. libvirt's default pool is
  # /var/lib/libvirt/images, which is this directory through the bind mount.
  systemd.tmpfiles.rules = lib.mkIf config.preservation.enable [
    "v /persist/var/lib/libvirt/images 0711 root root -"
    "h /persist/var/lib/libvirt/images - - - - +C"
  ];
}
