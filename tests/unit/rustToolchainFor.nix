{lib, ...}: let
  # Returns what toolchain.nix would be called with, instead of building a toolchain.
  argsFor = import ../../pkgs/rustToolchainFor/package.nix {
    inherit lib;
    callPackage = _: _: args:
      args;
  };
  settingsFor = dir: removeAttrs (argsFor dir) ["manifest"];
  versionFor = dir: lib.head (lib.splitString " " (argsFor dir).manifest.pkg.rust.version);
  throws = value: !(builtins.tryEval value).success;

  pinned = lib.attrNames (lib.importJSON ../../pkgs/rustToolchainFor/manifests.json);
  latest = versionFor ./.;
in {
  testNoFileGivesNewestPinnedStable = {
    expr =
      lib.elem latest pinned
      && lib.all (c: lib.hasPrefix "nightly-" c || lib.versionAtLeast latest c) pinned;
    expected = true;
  };
  testNoFileUsesDefaults = {
    expr = settingsFor ./.;
    expected = {
      components = [];
      targets = [];
      profile = "default";
    };
  };
  testMinorGivesNewestPatch = {
    expr = versionFor ./rust-projects/minor;
    expected = "1.85.1";
  };
  testTomlSettingsArePassedOn = {
    expr = settingsFor ./rust-projects/minor;
    expected = {
      components = ["rust-src"];
      targets = ["wasm32-unknown-unknown"];
      profile = "minimal";
    };
  };
  testLegacyFileWinsOverToml = {
    expr = versionFor ./rust-projects/legacy-wins;
    expected = "1.84.0";
  };
  testLegacyFileCanBeToml = {
    expr = versionFor ./rust-projects/legacy-toml;
    expected = "1.85.0";
  };
  testDatedNightly = {
    expr = lib.hasSuffix "-nightly" (versionFor ./rust-projects/nightly);
    expected = true;
  };
  testUnpinnedChannelThrows = {
    expr = throws (versionFor ./rust-projects/unpinned);
    expected = true;
  };
  testPathThrows = {
    expr = throws (versionFor ./rust-projects/path);
    expected = true;
  };
  testFileInsteadOfDirectoryThrows = {
    expr = throws (versionFor ./rust-projects/minor/rust-toolchain.toml);
    expected = true;
  };
}
