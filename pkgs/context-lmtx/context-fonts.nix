{
  lib,
  fetchFromGitHub,
}:
fetchFromGitHub {
  owner = "contextgarden";
  repo = "context-distribution-fonts";
  rev = "a56de0475742a218f603569a4f17c0b905b9e0b8";
  hash = "sha256-UaEb7jOKtQlRL1FFLYh4+16OgIvIW3/VgL36F2Gt1Hs=";

  meta = {
    description = "Fonts shipped with the ConTeXt LMTX distribution";
    homepage = "https://github.com/contextgarden/context-distribution-fonts";
    license = with lib.licenses; [ofl lppl13c cc-by-40 free];
  };
}
