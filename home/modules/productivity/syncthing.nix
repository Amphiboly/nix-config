# home/modules/productivity/syncthing.nix
#
# The per-user Syncthing daemon and its web GUI (loopback-only by default),
# with ~/Projects and ~/Documents shared bidirectionally between the hosts.
# Every host's device is in `devices` below (device IDs aren't secret); each
# host names the ones it shares with in local.syncthing.peers, in
# hosts/<name>/home.nix. A host's own identity (cert and key) comes from
# sops, in hosts/common.nix.
#
# guiCredentials is deliberately unset: the GUI only binds 127.0.0.1:8384,
# each host is single-user, and nothing off-box can reach it, so a login is
# just another secret to rotate for no real gain here. If that changes,
# wire services.syncthing.guiCredentials.passwordFile to a sops secret,
# same pattern as the CIFS credentials in modules/nixos/filesystems.nix.
{
  config,
  lib,
  ...
}: let
  devices = {
    datum.id = "6OG7NTW-KTKTQXR-2ANHOSO-AMQXKKI-5SOFVEL-UUGZ6MT-26CYGE2-DGFPPQ3";
    nostrum = {
      id = "YC3LO7V-H6HNGB5-NU2DKBE-KCJATID-MFOTKJO-AQZG6RU-HCBYG4P-RZ3J5QO";
      # Tailnet address only (2026-12-17). nostrum opens 22000 on tailscale0
      # alone, so "dynamic" made datum dial nostrum's LAN address and fill
      # nostrum's kernel log with refused connections (thousands an evening).
      addresses = ["tcp://nostrum.taildad098.ts.net:22000"];
    };
  };
  inherit (config.local.syncthing) peers;
in {
  options.local.syncthing.peers = lib.mkOption {
    type = lib.types.listOf (lib.types.enum (lib.attrNames devices));
    default = [];
    example = ["datum"];
    description = "The other hosts this one shares ~/Projects and ~/Documents with.";
  };

  config.services.syncthing = {
    enable = true;

    settings = {
        devices = lib.getAttrs peers devices;

        folders.projects = {
          id = "projects";
          path = "~/Projects";
          devices = peers;

          # Cheap insurance against a bad sync clobbering irreplaceable draft
          # content -- keeps a thinning history of changed/deleted files.
          versioning.type = "staggered";

          ignorePatterns = [
            # Version control -- never sync .git directly; each machine keeps
            # its own clone/checkout and syncs via git push/pull instead.
            "**/.git"

            # External git storage for document projects (Projects/git/<docname>
            # instead of an in-tree .git). Same reasoning as .git above.
            "/git"

            # Plaintext sops staging (~/Projects/nix/secrets.dec, on nostrum since
            # the merge; datum/secrets.dec and nostrum/secrets.dec before):
            # plaintext never goes through Syncthing (decided 2026-11-28).
            "**/secrets.dec"

            # Nix build outputs and dev-shell caches
            "**/result"
            "**/result-*"
            "**/.direnv"

            # ConTeXt/TeX build byproducts
            "**/*.log"
            "**/*.tuc"
            "**/*.top"
            "**/*.synctex.gz"
            "**/*-tmp.pdf"

            # LibreOffice/ODT lock and backup files
            "**/.~lock.*#"
            "**/*.bak"

            # Word/Excel owner files (~$name.docx) and Word's save-time temp
            # files (~WRL0001.tmp), written by the nostrum11 guest through the
            # RDP drive. (?d): Syncthing may delete them if they would keep a
            # directory deleted on the other side from going away.
            "(?d)**/~$*"
            "(?d)**/~WR*.tmp"

            # Editor swap/backup/tmp files
            "**/*.swp"
            "**/*.swo"
            "**/*~"
            "**/tmp"
            "**/.tmp"

            # Claude Code local, per-machine permission state -- deliberately
            # gitignored, shouldn't leak between machines any more than it
            # does between commits
            "**/.claude/settings.local.json"
          ];
        };

        # Working documents. Mostly the projects list, minus two patterns that
        # would hide real content here: "**/*.log" (Home Assistant, installer
        # and tax-software logs) and "**/*.bak" (may be a wanted backup).
        folders.documents = {
          id = "documents";
          path = "~/Documents";
          devices = peers;

          # Same insurance as projects.
          versioning.type = "staggered";

          ignorePatterns = [
            # Version control, in case a project ever lands here
            "**/.git"
            "/git"

            # Nix build outputs and dev-shell caches
            "**/result"
            "**/result-*"
            "**/.direnv"

            # ConTeXt/TeX build byproducts (not *.log, see above)
            "**/*.tuc"
            "**/*.top"
            "**/*.synctex.gz"
            "**/*-tmp.pdf"

            # LibreOffice lock files
            "**/.~lock.*#"

            # Word/Excel owner and temp files, as in projects
            "(?d)**/~$*"
            "(?d)**/~WR*.tmp"

            # Editor swap/backup/tmp files. The tmp dirs under Tax are scratch.
            "**/*.swp"
            "**/*.swo"
            "**/*~"
            "**/tmp"
            "**/.tmp"

            # Claude Code per-machine permission state
            "**/.claude/settings.local.json"
          ];
        };
    };
  };
}
