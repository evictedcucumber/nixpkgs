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
        (rust-bin.fromRustupToolchainFile ./rust-toolchain.toml)
      ])
      [
        pkgs.rust-bin
        pkgs.stable.rust-bin
      ];
in
pkgs.writeText "rust-bin-override" (
  builtins.unsafeDiscardStringContext (
    lib.concatMapStrings (toolchain: "${(overridden toolchain).drvPath}\n") toolchains
  )
)
