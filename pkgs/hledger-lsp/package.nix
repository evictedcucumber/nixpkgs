{
  lib,
  buildGo127Module,
  fetchFromGitHub,
}:

buildGo127Module (finalAttrs: {
  pname = "hledger-lsp";
  version = "0.4.3";

  src = fetchFromGitHub {
    owner = "juev";
    repo = "hledger-lsp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-stlOT/Oj/FVdotH597dICT170jA0UoW0ORA9emZGhBU=";
  };

  vendorHash = "sha256-imF6wCMC+5J94TQjZU0SXOwlw5SR/EB60GeYVS3O/iA=";

  subPackages = [ "cmd/hledger-lsp" ];

  ldflags = [
    "-s"
    "-w"
    "-X main.Version=${finalAttrs.version}"
  ];

  meta = {
    description = "Language server for hledger journal files";
    homepage = "https://github.com/juev/hledger-lsp";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    mainProgram = "hledger-lsp";
  };
})
