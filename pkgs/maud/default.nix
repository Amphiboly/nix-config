# maud (github:ikarius/maud), a Markdown *reader* for the Linux desktop:
# typeset view of a .md file (code highlighting, Mermaid, math via typst),
# redrawn on every save. Not an editor; it sits beside vim or Helix.
# Not in nixpkgs and upstream has no flake, so it's built here from source.
#
# Rust on GPUI (Zed's UI engine). Build inputs are upstream's list
# (fontconfig, freetype, xkbcommon, xkbcommon-x11). At run time GPUI
# dlopen()s the Wayland, Vulkan and X11 libraries, which no build input
# links, so they're added to the binary's RUNPATH (as nixpkgs' zed does);
# without that it can't find a display or a GPU.
#
# Upstream patches xattr 0.2.3 from its own tree (patches/), which the
# source tarball carries, so the vendored crates build as upstream's do.
#
# Tests are off: some open documents through GPUI, which needs a display.
#
# UPDATING: bump `version`, point `rev` at the release's commit (`gh api
# repos/ikarius/maud/commits/v<version> --jq .sha`), set `hash` and
# `cargoHash` to "" (lib.fakeHash),
# then
#
#   nix build .#maud
#
# Each run stops at the first hash mismatch and reports the real hash.
# Paste it in and rebuild. Source first, then cargo.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  fontconfig,
  freetype,
  libxkbcommon,
  libxcb,
  libX11,
  wayland,
  vulkan-loader,
}:
rustPlatform.buildRustPackage {
  pname = "maud";
  version = "0.5.0";

  src = fetchFromGitHub {
    owner = "ikarius";
    repo = "maud";
    # The v0.5.0 release commit. By commit, not tag: v0.4.0's tag was
    # re-created the morning after it was first pinned (2026-12-15), which
    # changed the tag's tarball and failed the build once the old copy was
    # garbage-collected (2026-12-25).
    rev = "cbef5f12016c0bcb726008ec746b358060425824";
    hash = "sha256-NCCDgfcJ6uE75q0NJTL94fwNgNx03MR1EsIKJXhbJF0=";
  };

  cargoHash = "sha256-gwKY0GjNe5yiijadQE1cEpN7zGCEffN37TqooJMSPAA=";

  cargoBuildFlags = ["-p" "maud"];

  nativeBuildInputs = [pkg-config];
  buildInputs = [fontconfig freetype libxkbcommon libxcb];

  doCheck = false;

  postInstall = ''
    install -Dm644 packaging/maud.desktop $out/share/applications/maud.desktop
    cp -r assets/icons $out/share/
  '';

  # strip = true in upstream's release profile; patchelf after it.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath [wayland vulkan-loader libxkbcommon libX11 libxcb]} $out/bin/maud
  '';

  meta = {
    description = "Native minimalist Markdown reader for the Linux desktop";
    homepage = "https://github.com/ikarius/maud";
    license = with lib.licenses; [mit asl20];
    mainProgram = "maud";
    platforms = lib.platforms.linux;
  };
}
