{
  lib,
  stdenvNoCC,
  fetchzip,
  installFonts,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "openmono";
  version = "1.001";

  src = fetchzip {
    url = "https://github.com/anomalyco/openmono/releases/download/v${finalAttrs.version}/OpenMono-${finalAttrs.version}.zip";
    hash = "sha256-5L4m2udoI+ZI7tLI3MQmxqYR55BJtZJnUBElMD1RwhM=";
  };

  outputs = [
    "out"
    "webfont"
  ];

  nativeBuildInputs = [ installFonts ];

  meta = {
    description = "Monospace family for code and terminals";
    homepage = "https://openmono.com";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
})
