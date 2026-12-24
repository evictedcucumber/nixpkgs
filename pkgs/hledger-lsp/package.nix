{
  lib,
  buildGo127Module,
  fetchFromGitHub,
}:

buildGo127Module (finalAttrs: {
  pname = "hledger-lsp";
  version = "0.4.4";

  src = fetchFromGitHub {
    owner = "juev";
    repo = "hledger-lsp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-sJB3fk/yGxv3ky7XvhR6B89IhveZWQzJ5+qRkHZO3Ks=";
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
