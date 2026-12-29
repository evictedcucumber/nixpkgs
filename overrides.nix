final: prev: {
  # The script comes first, so its bin/hledger-fmt hides upstream's.
  hledger-fmt = final.symlinkJoin {
    inherit (prev.hledger-fmt) pname version meta;
    paths = [
      (final.writeShellApplication {
        name = "hledger-fmt";
        runtimeInputs = with final; [
          coreutils
          diffutils
          findutils
          gawk
        ];
        runtimeEnv.HLEDGER_FMT = final.lib.getExe prev.hledger-fmt;
        text = builtins.readFile ./overrides/hledger-fmt.sh;
      })
      prev.hledger-fmt
    ];
  };
}
