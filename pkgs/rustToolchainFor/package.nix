# Rust toolchains from official dist manifests pinned in manifests.json.
{ lib, callPackage }:
let
  manifests = lib.importJSON ./manifests.json;
  stable = builtins.sort (a: b: builtins.compareVersions a b > 0) (
    lib.filter (channel: builtins.match "1\\.[0-9]+\\.[0-9]+" channel != null) (lib.attrNames manifests)
  );

  resolve =
    channel:
    let
      minor = builtins.match "(1\\.[0-9]+)" channel;
      found =
        if channel == "stable" then
          lib.head stable
        else if minor != null then
          lib.findFirst (lib.hasPrefix "${channel}.") null stable
        else
          channel;
    in
    if found != null && manifests ? ${found} then
      found
    else
      throw "rust channel '${channel}' is not in pkgs/rustToolchainFor/manifests.json; use stable, 1.x, 1.x.y, or nightly-YYYY-MM-DD, and add a missing 1.x.y or nightly-YYYY-MM-DD with pkgs/rustToolchainFor/update.sh <channel>";

  manifestUrl =
    channel:
    let
      nightly = builtins.match "nightly-(.*)" channel;
    in
    if nightly != null then
      "https://static.rust-lang.org/dist/${lib.head nightly}/channel-rust-nightly.toml"
    else
      "https://static.rust-lang.org/dist/channel-rust-${channel}.toml";

  # As in rustup, a one-line rust-toolchain file holds only a channel, and anything else is TOML.
  readToolchainFile =
    file:
    let
      text = lib.trim (builtins.readFile file);
    in
    if baseNameOf file == "rust-toolchain" && !lib.hasInfix "\n" text then
      { channel = text; }
    else
      (builtins.fromTOML text).toolchain;
in
# The toolchain from `dir`'s rust-toolchain or rust-toolchain.toml file, else the latest stable.
dir:
let
  file = lib.findFirst builtins.pathExists null [
    (dir + "/rust-toolchain")
    (dir + "/rust-toolchain.toml")
  ];
  toolchain =
    if !lib.pathIsDirectory dir then
      throw "rustToolchainFor takes the directory that holds the rust-toolchain file, not '${toString dir}'"
    else if file == null then
      { }
    else
      readToolchainFile file;
  channel =
    if toolchain ? path then
      throw "rustToolchainFor doesn't support 'path' in ${toString file}; use 'channel'"
    else
      resolve (toolchain.channel or "stable");
in
callPackage ./toolchain.nix { } {
  manifest = builtins.fromTOML (
    builtins.readFile (
      builtins.fetchurl {
        url = manifestUrl channel;
        sha256 = manifests.${channel};
      }
    )
  );
  components = toolchain.components or [ ];
  targets = toolchain.targets or [ ];
  profile = toolchain.profile or "default";
}
