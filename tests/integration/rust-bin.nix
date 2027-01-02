{
  lib,
  pkgs,
}: let
  stable = pkgs.stable.rust-bin;
  nightly.channel = "nightly-2026-11-19";
  throws = value: !(builtins.tryEval value).success;
in {
  testNightly = {
    expr = lib.hasInfix "nightly" (pkgs.rust-bin.fromRustupToolchain nightly).version;
    expected = true;
  };
  testStablePackagesHaveOnlyTheAllowList = {
    expr = lib.attrNames stable;
    expected = [
      "beta"
      "distRoot"
      "fromRustupToolchain"
      "fromRustupToolchainFile"
      "stable"
    ];
  };
  testStablePackagesAllowStable = {
    expr = (stable.fromRustupToolchain {channel = "1.85.0";}).version;
    expected = "1.85.0";
  };
  testStablePackagesRefuseNightly = {
    expr = throws (stable.fromRustupToolchain nightly).version;
    expected = true;
  };
  testStablePackagesRefuseNightlyFile = {
    expr = throws (stable.fromRustupToolchainFile ../unit/rust-projects/nightly/rust-toolchain.toml)
      .version;
    expected = true;
  };
  testStablePackagesLackThisOverlay = {
    expr = pkgs.stable ? hledger-commit;
    expected = false;
  };
}
