# nixpkgs

My own custom nixpkgs: `nixos-unstable` plus packages it lacks and overrides of ones it has, updated daily. Only `x86_64-linux` is supported.

## Features

- Helium browser, with NixOS and home-manager modules
- `hledger-lsp`, and a safer `hledger-fmt` that refuses to write a journal if formatting would change its text
- `hledger-commit`, which commits journals with a generated message, and `hledger-check-amounts`, which checks how amounts are written
- OpenMono and OpenMono Nerd fonts
- `pkgs.rustToolchainFor`: a Rust toolchain from your project's `rust-toolchain` file
- [rust-overlay](https://github.com/oxalica/rust-overlay)'s `pkgs.rust-bin`
- `pkgs.stable`: the current NixOS release, for when a package is broken on unstable

## Install

Add this repo to your flake, and take nixpkgs and home-manager from it:

```nix
inputs = {
  my-nixpkgs.url = "github:evictedcucumber/nixpkgs";
  nixpkgs.follows = "my-nixpkgs/nixpkgs";
  home-manager.follows = "my-nixpkgs/home-manager"; # only if you use it
};
```

Then apply the overlays. In a project:

```nix
pkgs = import nixpkgs {
  system = "x86_64-linux";
  overlays = [
    my-nixpkgs.overlays.default
    my-nixpkgs.overlays.stable # only for pkgs.stable
  ];
};
```

In NixOS, set `nixpkgs.overlays` to the same list.

To update everything, run `nix flake update my-nixpkgs`.

## Usage

### Without installing

Run a program, or build any package into `./result`:

```bash
nix run github:evictedcucumber/nixpkgs#helium
```

```bash
nix build github:evictedcucumber/nixpkgs#helium
```

### Rust toolchains

`rustToolchainFor` takes the directory that holds your `rust-toolchain.toml` or `rust-toolchain` file, and gives the latest stable Rust if there is none:

```nix
devShells.x86_64-linux.default = pkgs.mkShell {
  packages = [ (pkgs.rustToolchainFor ./.) ];
};
```

The channel can be `stable`, a version (`1.85` or `1.85.0`), or a dated nightly (`nightly-2026-11-19`), if this repo has [pinned it](pkgs/rustToolchainFor/manifests.json). For any other, use `pkgs.rust-bin`.

### Helium modules

The NixOS module sets system-wide policies, which Chromium also reads, and force-installs extensions. The home-manager module installs the browser. Neither needs the overlay.

```nix
# NixOS
imports = [ inputs.my-nixpkgs.nixosModules.helium ];
programs.helium = {
  enable = true;
  extensions = [ "nngceckbapebfimnlniiiahkandclblb" ]; # Bitwarden
  policies.PasswordManagerEnabled = false;
};
```

```nix
# home-manager
imports = [ inputs.my-nixpkgs.homeModules.helium ];
programs.helium = {
  enable = true;
  commandLineArgs = [ "--enable-wayland-ime" ];
  nativeMessagingHosts = [ pkgs.keepassxc ];
  dictionaries = [ pkgs.hunspellDictsChromium.en_US ];
};
```

Extensions install only after you enable Helium services in its first-run setup (`helium://setup`).

## Contributing

Run `nix develop -c just --list` for the build, test and format commands. See [CLAUDE.md](CLAUDE.md) for the layout and how to add or override packages.
