{
  lib,
  stdenvNoCC,
  fetchzip,
  installFonts,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "openmono-nerd";
  version = "1.002";

  __structuredAttrs = true;
  strictDeps = true;

  outputs = [
    "out"
    "webfont"
  ];

  src = fetchzip {
    url = "https://github.com/anomalyco/openmono/releases/download/v${finalAttrs.version}/OpenMonoNerd-${finalAttrs.version}.zip";
    hash = "sha256-5XKNdtEeVDp7WaiW2OK2cNtpyLNQMzERfohdB0RrL+k=";
  };

  nativeBuildInputs = [ installFonts ];

  meta = {
    description = "OpenMono with Nerd Fonts icons, for terminals";
    homepage = "https://openmono.com";
    changelog = "https://github.com/anomalyco/openmono/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
})
