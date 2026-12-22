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
  both = pkgs.rustToolchainFor ./both;

  fakeToolchain =
    version: args:
    pkgs.callPackage ../../pkgs/rustToolchainFor/toolchain.nix { } (
      {
        manifest = {
          pkg = {
            rust = { inherit version; };
            rustc.target.x86_64-unknown-linux-gnu = {
              available = true;
              xz_url = "https://example.com/rustc.tar.xz";
              xz_hash = lib.fakeSha256;
            };
            gone.target."*".available = false;
          };
          profiles = {
            default = [
              "rustc"
              "gone"
            ];
            minimal = [ ];
          };
        };
      }
      // args
    );
  installs = version: flag: lib.hasInfix flag (fakeToolchain version { }).installPhase;
  fakeUrls = args: map (src: src.url) (fakeToolchain "1.85.0 (x)" args).srcs;
  fails = args: !(builtins.tryEval (builtins.deepSeq (fakeUrls args) null)).success;
in
assert pinned.version == "1.85.0";
assert unpinned.version == latestStable;
assert minor.version == latest185;
assert legacy.version == "1.85.0";
assert both.version == "1.85.0";
assert installs "1.90.0 (x)" "-Clinker-features=-lld";
assert installs "1.80.0-nightly (x)" "-Zlinker-features=-lld";
assert !installs "1.79.0-nightly (x)" "linker-features";
assert !installs "1.89.0 (x)" "linker-features";
assert fakeUrls { } == [ "https://example.com/rustc.tar.xz" ];
assert fakeUrls { profile = "minimal"; } == [ ];
assert fails { profile = "bogus"; };
assert fails { components = [ "bogus" ]; };
assert fails { components = [ "gone" ]; };
assert fails { targets = [ "bogus" ]; };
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
