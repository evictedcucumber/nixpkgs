# Evaluate rustToolchainFor without building a toolchain.
pkgs:
let
  inherit (pkgs) lib;
  stableVersions = lib.sort (a: b: lib.versionOlder a b) (
    lib.filter (channel: builtins.match "1\\.[0-9]+\\.[0-9]+" channel != null) (
      lib.attrNames (lib.importJSON ../../pkgs/rustToolchainFor/manifests.json)
    )
  );
  latestStable = lib.last stableVersions;
  latest185 = lib.last (lib.filter (lib.hasPrefix "1.85.") stableVersions);
  nightlyUrls = map (src: src.url) nightly.srcs;
  hasUrl = name: lib.any (url: lib.hasInfix "/${name}-" url) nightlyUrls;
  pinned = pkgs.rustToolchainFor ./pinned;
  unpinned = pkgs.rustToolchainFor ./.;
  nightly = pkgs.rustToolchainFor ./nightly;
  minor = pkgs.rustToolchainFor ./minor;
  legacy = pkgs.rustToolchainFor ./legacy;
in
assert pinned.version == "1.85.0";
assert unpinned.version == latestStable;
assert minor.version == latest185;
assert legacy.version == "1.85.0";
assert lib.hasInfix "nightly" nightly.version;
assert lib.all hasUrl [
  "rust-std"
  "clippy"
  "rustfmt"
  "rust-src"
];
assert lib.any (lib.hasInfix "wasm32-unknown-unknown") nightlyUrls;
assert !(builtins.tryEval (pkgs.rustToolchainFor ./beta).drvPath).success;
pkgs.writeText "rust-toolchain-for" (
  builtins.unsafeDiscardStringContext ''
    ${pinned.drvPath}
    ${unpinned.drvPath}
    ${nightly.drvPath}
  ''
)
