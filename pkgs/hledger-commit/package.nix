{
  lib,
  writeShellApplication,
  coreutils,
  git,
  gnugrep,
  gnused,
}:

writeShellApplication {
  name = "hledger-commit";
  runtimeInputs = [
    coreutils
    git
    gnugrep
    gnused
  ];
  text = builtins.readFile ./hledger-commit.sh;
  meta = {
    description = "Commit hledger journals with a generated Conventional Commits message";
    platforms = lib.platforms.unix;
  };
}
