# Overrides of packages that already exist in nixpkgs.
final: prev: {
  hledger-fmt = final.writeShellApplication {
    name = "hledger-fmt";
    runtimeInputs = with final; [
      gawk
      diffutils
      findutils
    ];
    runtimeEnv.HLEDGER_FMT = final.lib.getExe prev.hledger-fmt;
    text = builtins.readFile ./overrides/hledger-fmt.sh;
  };
}
