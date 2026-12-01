# Stable nixpkgs as `pkgs.stable`, with rust-overlay's `rust-bin` (no nightlies) but without this repo's packages or overrides.
nixpkgs-stable: final: prev: {
  stable = import nixpkgs-stable {
    inherit (prev.stdenv.hostPlatform) system;
    overlays = [
      (final: prev: {
        # Nightly toolchains are only offered on unstable.
        rust-bin =
          let
            rust-bin = final.callPackage ./pkgs/rust-bin/package.nix { };
            noNightly =
              f: arg:
              let
                toolchain = f arg;
              in
              if final.lib.hasInfix "nightly" toolchain.version then
                throw "nightly Rust toolchains are only in pkgs.rust-bin, not pkgs.stable.rust-bin"
              else
                toolchain;
          in
          removeAttrs rust-bin [
            "nightly"
            "selectLatestNightlyWith"
            "fromRustcRev"
            "_internal"
            "override"
            "overrideDerivation"
          ]
          // {
            fromRustupToolchain = noNightly rust-bin.fromRustupToolchain;
            fromRustupToolchainFile = noNightly rust-bin.fromRustupToolchainFile;
          };
      })
    ];
    # Only these keys: the full evaluated unstable config fails stable's option types.
    config = prev.lib.intersectAttrs {
      allowUnfree = null;
      allowUnfreePredicate = null;
      permittedInsecurePackages = null;
      allowInsecurePredicate = null;
    } prev.config;
  };
}
