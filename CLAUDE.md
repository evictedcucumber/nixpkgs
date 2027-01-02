# CLAUDE.md

A flake that adds packages to nixpkgs and overrides existing ones, for use in other projects.

## Layout

- `flake.nix`: outputs `overlays.default` (`overlay.nix`), `overlays.stable`, `legacyPackages` (nixpkgs with the overlay), `packages` (only what this repo adds or overrides), `checks`, `nixosModules`, `homeModules`, `formatter`, and `devShells`. Only `x86_64-linux` is supported. The checks are:
  - those packages
  - what the modules generate from a sample config (`modules/checks.nix`)
  - `rust-toolchain`: the latest stable toolchain from `rustToolchainFor`
  - the tests in `tests/`
- `justfile`: the project's commands. `lefthook.yml`: git hooks, installed by the dev shell. Pre-commit formats staged Nix files and runs shellcheck on staged scripts and bats files; pre-push runs `just check`.
- `pkgs/rustToolchainFor/`: `pkgs.rustToolchainFor dir`, the toolchain from `dir`'s rust-toolchain file (`rust-toolchain` wins over `rust-toolchain.toml`, as in rustup), else the latest stable in `manifests.json`. Channels: `stable` (newest pinned stable), `1.x.y`, `1.x` (newest pinned patch), and `nightly-YYYY-MM-DD`; others throw. `toolchain.nix` builds one toolchain from a parsed dist manifest and from 1.90 wraps `rustc` and `clippy-driver` with `rustc-wrapper.sh`, which adds `-Clinker-features=-lld` for x86_64-unknown-linux-gnu so they link through the cc wrapper (which sets the rpath) instead of the bundled rust-lld; `manifests.json` maps channel to the hash of its official dist manifest; `update.sh [channel...]` adds channels, or the latest stable and nightly with no arguments. It validates channel names, skips ones that fail, writes the rest, and exits 1 only if any failed and none were added, since CI drops a failed update.
- `pkgs/rust-bin/`: oxalica/rust-overlay's `rust-bin`, from the commit pinned in `source.json`. `update.sh` pins the latest commit (found with `git ls-remote`; needs nix, git, and jq). The root `overlay-stable.nix` also adds it to `pkgs.stable` without nightlies, as an allow-list: only `stable`, `beta`, `distRoot`, and wrapped `fromRustupToolchain` and `fromRustupToolchainFile`, which throw when the resulting toolchain is a nightly. Everything else, including anything rust-overlay adds later, is left out.
- Inputs `nixpkgs`, `nixpkgs-stable`, and `home-manager`: consumers follow them (`nixpkgs.follows = "my-nixpkgs/nixpkgs"`, `home-manager.follows = "my-nixpkgs/home-manager"`) instead of pinning their own, so keep them even if this repo stops using one.
- `overlay.nix`: calls every `pkgs/<name>/package.nix` with `callPackage`, then applies `overrides.nix`. `packages` and `checks` leave out `rust-bin` and `rustToolchainFor`, which aren't packages; add any other non-package to that list in `flake.nix`.
- `pkgs/<name>/package.nix`: a package that nixpkgs lacks. The directory name is the attribute name. No registration needed.
- `modules/nixos/<name>.nix`, `modules/home-manager/<name>.nix`: NixOS and home-manager modules, exported by hand in `flake.nix`. A module's default package is `pkgs.callPackage` on its `pkgs/<name>/package.nix`, so it works without the overlay. Add a sample config for each module to `modules/checks.nix`, which `nix flake check` evaluates and builds.
- `tests/default.nix`: the test suites, each a check. `unit-*` runs one script or function with stubs for what it calls; `integration-*` runs the built packages and modules. Suites are [bats](https://bats-core.readthedocs.io) files, or Nix files of `lib.runTests` cases.
- `overrides.nix`: changes to packages nixpkgs already has (`prev.<pkg>.override` / `overrideAttrs`), or replacements that wrap `prev.<pkg>`, such as `hledger-fmt`. Files an override reads live in `overrides/`. CI's update loop covers only `pkgs/`, so overrides follow nixpkgs through `nix flake update`.
- `overlay-stable.nix` (`overlays.stable`): exposes the `nixpkgs-stable` input as `pkgs.stable`, with `pkgs/rust-bin` but untouched by this repo's overlay. Bump its branch in `flake.nix` after each NixOS release.
- `.github/workflows/update.yml`: runs daily at 01:00 SAST, on schedule only (no manual trigger), and calls two reusable workflows from [evictedcucumber/ci](https://github.com/evictedcucumber/ci) at `@v1`, so change how updates work there, not here. `update-flake.yml` updates `flake.lock`; `update-nix-packages.yml` then updates each package in `pkgs/` with its `update.sh` if it has one, else `nix-update`, even if the inputs failed. Each pushes only what passes `nix flake check`. A package whose update fails keeps its old version and fails the run. Only one run goes at a time: a new run cancels any run in progress.

## Adding or overriding a package

- New package: create `pkgs/<name>/package.nix`, written like a nixpkgs `package.nix` (`{ lib, stdenv, fetchurl, ... }: ...`), with `pname`, `version`, and `meta` (`description`, `homepage`, `license`, `platforms`, `mainProgram`).
- Fetch sources so `nix-update` can bump them: a versioned URL or `fetchFromGitHub` with `rev`/`tag` built from `version`. If it can't, add an executable `update.sh`, which CI runs instead (see `pkgs/rust-bin/`). It must change only files in the package's directory and print the new version, or nothing if there is none. CI provides nix, git, curl, and jq.
- A script kept in this repo (see `pkgs/hledger-commit/`) is a `writeShellApplication` with no version, and needs an `update.sh` that does nothing so CI doesn't run `nix-update` on it.
- CI builds every package on a GitHub runner, so prefer upstream release binaries over source builds that would exceed runner limits (Chromium-based browsers, for example).
- Override: add an entry to `overrides.nix`. Use `final` for dependencies and `prev` for the package being overridden.
- Only add what is missing or must differ from nixpkgs. Remove an entry once nixpkgs provides it.

## Commands

- `git add -N <new files>` first: flakes only see tracked files.
- List the recipes (format, evaluate, build, test, check, update): `nix develop -c just --list`. Run one with `nix develop -c just <recipe>`.
- With Nix 2.35, nix-update fails on flakes ([nix-update#687](https://github.com/Mic92/nix-update/issues/687)), so the dev shell uses one built against Nix 2.34, falling back to `pkgs.nix` once nixpkgs removes 2.34.
- Hashes: set `lib.fakeHash`, build, and copy the `got:` value. Never guess one.

## Conventions

- Tests: when you add or change logic, such as a script, a function, or a module option, cover it in `tests/`. A package that only repackages upstream needs none, since the checks build it. Tests must pass after any automatic update, so don't assert versions that updates change.
- CI only runs the updates in `update.yml`, which call `nix flake check`, tests included, before pushing. Don't add other workflows or jobs.
- Commits follow Conventional Commits, scoped by package where it applies (`feat(helium): add package`, `fix(foo): ...`).
- Don't edit `flake.lock` by hand.
