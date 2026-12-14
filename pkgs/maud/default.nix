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
# `maud --version` says 0.3.0 at the v0.4.0 tag: upstream bumped the
# workspace version but not the crates'. The tag is what counts.
#
# Tests are off: some open documents through GPUI, which needs a display.
#
# UPDATING: bump `version`, set `hash` and `cargoHash` to "" (lib.fakeHash),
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
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "maud";
  version = "0.4.0";

  src = fetchFromGitHub {
    owner = "ikarius";
    repo = "maud";
    tag = "v${finalAttrs.version}";
    hash = "sha256-86CqYCX0fJ2Npc4CynYkV55lJaihKB9FeYrlWojpvak=";
  };

  cargoHash = "sha256-8iBWT2ADc1nCxXMHL+dxSEt5DIfXgYy/2G8AH0tmxLg=";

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
})
