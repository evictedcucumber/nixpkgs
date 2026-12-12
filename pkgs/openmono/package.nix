{
  lib,
  stdenvNoCC,
  fetchzip,
  installFonts,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "openmono";
  version = "1.002";

  __structuredAttrs = true;
  strictDeps = true;

  outputs = [
    "out"
    "webfont"
  ];

  src = fetchzip {
    url = "https://github.com/anomalyco/openmono/releases/download/v${finalAttrs.version}/OpenMono-${finalAttrs.version}.zip";
    hash = "sha256-skOi9TO/milD838zRx8hiMFm1ZL0ScJJb6S8t26/llw=";
  };

  nativeBuildInputs = [ installFonts ];

  meta = {
    description = "Monospace family for code and terminals";
    homepage = "https://openmono.com";
    changelog = "https://github.com/anomalyco/openmono/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
})
