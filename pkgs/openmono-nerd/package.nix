{
  lib,
  stdenvNoCC,
  fetchzip,
  installFonts,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "openmono-nerd";
  version = "1.001";

  src = fetchzip {
    url = "https://github.com/anomalyco/openmono/releases/download/v${finalAttrs.version}/OpenMonoNerd-${finalAttrs.version}.zip";
    hash = "sha256-amkYYg7UxD2c70KpXrFATAtILtQ1RGYH+9dMOd/3x9w=";
  };

  outputs = [
    "out"
    "webfont"
  ];

  nativeBuildInputs = [ installFonts ];

  meta = {
    description = "OpenMono with Nerd Fonts icons, for terminals";
    homepage = "https://openmono.com";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
})
