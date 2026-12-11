# Evaluate rust-overlay's toolchain `.override` in pkgs.rust-bin and pkgs.stable.rust-bin without building a toolchain.
pkgs:
let
  inherit (pkgs) lib;
  has = name: toolchain: lib.any (path: lib.hasInfix name (baseNameOf path)) toolchain.paths;
  overridden =
    toolchain:
    let
      result = toolchain.override {
        extensions = [ "rust-src" ];
        targets = [ "wasm32-unknown-unknown" ];
      };
    in
    assert !has "rust-src" toolchain && has "rust-src" result;
    assert !has "wasm32-unknown-unknown" toolchain && has "wasm32-unknown-unknown" result;
    result;
  toolchains =
    lib.concatMap
      (rust-bin: [
        rust-bin.stable.latest.default
        (rust-bin.fromRustupToolchainFile ../rust-toolchain-for/pinned/rust-toolchain.toml)
      ])
      [
        pkgs.rust-bin
        pkgs.stable.rust-bin
      ];
  stable = pkgs.stable.rust-bin;
in
assert lib.all (name: !(stable ? ${name})) [
  "nightly"
  "selectLatestNightlyWith"
  "fromRustcRev"
  "_internal"
  "override"
  "overrideDerivation"
];
assert
  !(builtins.tryEval (stable.fromRustupToolchain { channel = "nightly-2025-01-04"; }).version)
  .success;
assert
  !(builtins.tryEval (stable.fromRustupToolchainFile (
    pkgs.writeText "rust-toolchain.toml" ''
      [toolchain]
      channel = "nightly-2025-01-04"
    ''
  )).version).success;
pkgs.writeText "rust-bin-override" (
  builtins.unsafeDiscardStringContext (
    lib.concatMapStrings (toolchain: "${(overridden toolchain).drvPath}\n") toolchains
  )
)
