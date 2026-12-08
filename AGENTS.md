# AGENTS.md

A flake that adds packages to nixpkgs and overrides existing ones, for use in other projects.

## Layout

- `flake.nix`: outputs `overlays.default` (`overlay.nix`), `overlays.stable`, `legacyPackages` (nixpkgs with the overlay), `packages` (only what this repo adds or overrides), `checks` (those packages, the module checks, `checks/rust-toolchain-for`, which evaluates `rustToolchainFor` without building a toolchain, `checks/rust-toolchain-build`, which builds the latest stable toolchain with clippy, rustfmt, rust-analyzer, rust-docs, and rust-src and uses each on a crate, and `checks/rust-toolchain-make-rust-platform`, which builds, tests, and runs a crate that links openssl with that toolchain through `makeRustPlatform`, and `checks/rust-bin-override`, which evaluates rust-overlay's toolchain `.override` in `pkgs.rust-bin` and `pkgs.stable.rust-bin`), `nixosModules`, `homeModules`, and `formatter`. Only `x86_64-linux` is supported.
- `pkgs/rustToolchainFor/`: `pkgs.rustToolchainFor dir`, the toolchain from `dir`'s rust-toolchain file (stable `1.x.y` or `1.x`, dated `nightly-YYYY-MM-DD`), else the latest stable in `manifests.json`. Other channels throw. `toolchain.nix` builds one toolchain from a parsed dist manifest, and from 1.90 on wraps `rustc` with `rustc-wrapper.sh`, which adds `-Clinker-features=-lld` for x86_64-unknown-linux-gnu so it links through the cc wrapper (which sets the rpath) instead of the bundled rust-lld; `manifests.json` maps channel to the hash of its official dist manifest; `update.sh [channel...]` adds channels, or the latest stable and nightly with no arguments.
- `pkgs/rust-bin/`: oxalica/rust-overlay's `rust-bin`, from the commit pinned in `source.json`. `update.sh` pins the latest commit. The root `overlay-stable.nix` also adds it to `pkgs.stable` without nightlies: it drops `nightly`, `selectLatestNightlyWith`, `fromRustcRev`, `_internal`, and `override*` (which would restore them), and the `fromRustupToolchain*` functions throw on a nightly channel.
- Inputs `nixpkgs`, `nixpkgs-stable`, and `home-manager`: consumers follow them (`nixpkgs.follows = "my-nixpkgs/nixpkgs"`, `home-manager.follows = "my-nixpkgs/home-manager"`) instead of pinning their own, so keep them even if this repo stops using one.
- `overlay.nix`: calls every `pkgs/<name>/package.nix` with `callPackage`, then applies `overrides.nix`. `packages` and `checks` keep only the derivations, so `rust-bin` and `rustToolchainFor` are left out.
- `pkgs/<name>/package.nix`: a package that nixpkgs lacks. The directory name is the attribute name. No registration needed.
- `modules/nixos/<name>.nix`, `modules/home-manager/<name>.nix`: NixOS and home-manager modules, exported by hand in `flake.nix`. A module's default package is `pkgs.callPackage` on its `pkgs/<name>/package.nix`, so it works without the overlay. Add a sample config for each module to `modules/checks.nix`, which `nix flake check` evaluates and builds.
- `overrides.nix`: changes to packages nixpkgs already has (`prev.<pkg>.override` / `overrideAttrs`).
- `overlay-stable.nix` (`overlays.stable`): exposes the `nixpkgs-stable` input as `pkgs.stable`, with `pkgs/rust-bin` but untouched by this repo's overlay. Bump its branch in `flake.nix` after each NixOS release.
- `.github/workflows/update.yml`: runs daily at 01:00 SAST (23:00 UTC). It runs `nix flake update`, runs each package's `update.sh` if it has one, else `nix-update`, runs `nix flake check`, then pushes one commit per change straight to the branch. Only one run goes at a time: a scheduled run cancels any run in progress, and a manual run waits for it.

## Adding or overriding a package

- New package: create `pkgs/<name>/package.nix`, written like a nixpkgs `package.nix` (`{ lib, stdenv, fetchurl, ... }: ...`), with `pname`, `version`, and `meta` (`description`, `homepage`, `license`, `platforms`, `mainProgram`).
- Fetch sources so `nix-update` can bump them: a versioned URL or `fetchFromGitHub` with `rev`/`tag` built from `version`. If it can't, add an executable `update.sh` that updates the package's files and prints what changed, which CI runs instead (see `pkgs/rust-bin/`).
- CI builds every package on a GitHub runner, so prefer upstream release binaries over source builds that would exceed runner limits (Chromium-based browsers, for example).
- Override: add an entry to `overrides.nix`. Use `final` for dependencies and `prev` for the package being overridden.
- Only add what is missing or must differ from nixpkgs. Remove an entry once nixpkgs provides it.

## Commands

- `git add -N <new files>` first: flakes only see tracked files.
- Format: `nix fmt`
- Evaluate: `nix flake check --no-build`
- Build one package: `nix build .#<name> --no-link -L`
- Build everything: `nix flake check -L`
- Bump one package: `nix run --inputs-from . nixpkgs#nix-update -- --flake <name>`
- Hashes: set `lib.fakeHash`, build, and copy the `got:` value. Never guess one.

## Conventions

- Commits follow Conventional Commits, scoped by package where it applies (`feat(helium): add package`, `fix(foo): ...`).
- Don't edit `flake.lock` by hand.
