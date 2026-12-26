final: prev: {
  hledger-fmt = final.writeShellApplication {
    name = "hledger-fmt";
    runtimeInputs = with final; [
      gawk
      diffutils
      findutils
    ];
    # nixpkgs' postInstall looks for the man page where newer Cargo no longer puts it. The wrapper doesn't expose it.
    runtimeEnv.HLEDGER_FMT = final.lib.getExe (prev.hledger-fmt.overrideAttrs { postInstall = ""; });
    text = builtins.readFile ./overrides/hledger-fmt.sh;
  };
}
