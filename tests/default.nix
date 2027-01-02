# Unit tests run one script or function, with stubs for what it calls. Integration tests run the built packages and modules.
{
  pkgs,
  rust-toolchain,
  helium-nixos-module,
  helium-home-module,
}: let
  inherit (pkgs) lib;

  drvName = lib.replaceStrings ["/"] ["-"];

  batsTest = name: args:
    pkgs.runCommand (drvName name)
    (args // {nativeBuildInputs = [pkgs.bats] ++ args.nativeBuildInputs or [];})
    ''
      export HOME=$TMPDIR
      bats --print-output-on-failure ${./. + "/${name}.bats"}
      touch $out
    '';

  evalTest = name: let
    failures = lib.runTests (import (./. + "/${name}.nix") {inherit lib pkgs;});
  in
    if failures == []
    then pkgs.runCommand (drvName name) {} "touch $out"
    else throw "${name} failed: ${lib.generators.toPretty {} failures}";
in {
  unit-hledger-check-amounts = batsTest "unit/hledger-check-amounts" {
    nativeBuildInputs = [pkgs.hledger-check-amounts];
  };
  unit-hledger-fmt = batsTest "unit/hledger-fmt" {
    nativeBuildInputs = [pkgs.gawk];
    SCRIPT = ../overrides/hledger-fmt.sh;
  };
  unit-rustc-wrapper = batsTest "unit/rustc-wrapper" {
    SCRIPT = ../pkgs/rustToolchainFor/rustc-wrapper.sh;
  };
  unit-rustToolchainFor = evalTest "unit/rustToolchainFor";
  unit-update-rust-bin = batsTest "unit/update-rust-bin" {
    nativeBuildInputs = [pkgs.jq];
    SCRIPT = ../pkgs/rust-bin/update.sh;
  };
  unit-update-rustToolchainFor = batsTest "unit/update-rustToolchainFor" {
    nativeBuildInputs = [pkgs.jq];
    SCRIPT = ../pkgs/rustToolchainFor/update.sh;
  };

  integration-helium-modules = batsTest "integration/helium-modules" {
    nativeBuildInputs = [pkgs.jq];
    POLICIES = helium-nixos-module;
    GENERATION = helium-home-module;
  };
  integration-hledger-commit = batsTest "integration/hledger-commit" {
    nativeBuildInputs = [
      pkgs.git
      pkgs.hledger-commit
    ];
  };
  integration-hledger-fmt = batsTest "integration/hledger-fmt" {
    nativeBuildInputs = [
      pkgs.hledger
      pkgs.hledger-fmt
    ];
  };
  integration-rust-bin = evalTest "integration/rust-bin";
  integration-rust-toolchain = batsTest "integration/rust-toolchain" {
    nativeBuildInputs = [
      rust-toolchain
      pkgs.stdenv.cc
    ];
    buildInputs = [pkgs.zlib];
  };
}
