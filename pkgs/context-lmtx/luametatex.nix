{
  lib,
  stdenv,
  cmake,
  contextSrc,
  version,
}:
stdenv.mkDerivation {
  pname = "luametatex";
  inherit version;

  src = contextSrc;
  sourceRoot = "${contextSrc.name}/source/luametatex";

  strictDeps = true;
  enableParallelBuilding = true;

  nativeBuildInputs = [cmake];

  installPhase = ''
    runHook preInstall
    install -Dm755 luametatex $out/bin/luametatex
    runHook postInstall
  '';

  meta = {
    description = "TeX engine of ConTeXt LMTX, a lean successor of LuaTeX";
    homepage = "https://www.pragma-ade.nl/luametatex-1.htm";
    license = lib.licenses.gpl2Plus;
    mainProgram = "luametatex";
    platforms = lib.platforms.unix;
  };
}
