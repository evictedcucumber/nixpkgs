# AGENTS.md

A flake that adds packages to nixpkgs and overrides existing ones, for use in other projects.

## Layout

- `flake.nix`: outputs `overlays.default` (`overlay.nix`), `overlays.stable`, `legacyPackages` (nixpkgs with the overlay), `packages` (only what this repo adds or overrides), `checks`, `nixosModules`, `homeModules`, `formatter`, and `devShells`. Only `x86_64-linux` is supported. The checks are:
  - those packages
  - the module checks (`modules/checks.nix`)
  - `checks/rust-toolchain-for`: evaluates `rustToolchainFor` without building a toolchain, and `toolchain.nix` with a fake manifest
  - `checks/rust-toolchain-build`: builds the latest stable toolchain with clippy, rustfmt, rust-analyzer, rust-docs, and rust-src and uses each on a crate
  - `checks/rust-toolchain-make-rust-platform`: builds, tests, and runs a crate that links openssl with that toolchain through `makeRustPlatform`
  - `checks/rust-bin-override`: evaluates rust-overlay's toolchain `.override` in `pkgs.rust-bin` and `pkgs.stable.rust-bin`, and checks that `pkgs.stable.rust-bin` leaves out nightlies
  - `checks/rustc-wrapper`: runs `rustc-wrapper.sh` around a stub rustc
  - `checks/update-scripts`: runs each `update.sh` offline with stubbed network commands
  - `checks/hledger-fmt`: runs the `hledger-fmt` override on a sample journal, as `hledger-fmt-override`
- `justfile`: the project's commands. `lefthook.yml`: git hooks, installed by the dev shell. Pre-commit formats staged Nix files and runs shellcheck on staged scripts; pre-push runs `just check`.
- `pkgs/rustToolchainFor/`: `pkgs.rustToolchainFor dir`, the toolchain from `dir`'s rust-toolchain file (`rust-toolchain` wins over `rust-toolchain.toml`, as in rustup), else the latest stable in `manifests.json`. Channels: `stable` (newest pinned stable), `1.x.y`, `1.x` (newest pinned patch), and `nightly-YYYY-MM-DD`; others throw. `toolchain.nix` builds one toolchain from a parsed dist manifest and wraps `rustc` with `rustc-wrapper.sh`, which adds `-Clinker-features=-lld` (from 1.90) or `-Zlinker-features=-lld` (nightlies from 1.80 to before 1.90) for x86_64-unknown-linux-gnu so it links through the cc wrapper (which sets the rpath) instead of the bundled rust-lld; `manifests.json` maps channel to the hash of its official dist manifest; `update.sh [channel...]` adds channels, or the latest stable and nightly with no arguments. It validates channel names, skips ones that fail, writes the rest, and exits 1 if any failed.
- `pkgs/rust-bin/`: oxalica/rust-overlay's `rust-bin`, from the commit pinned in `source.json`. `update.sh` pins the latest commit (found with `git ls-remote`; needs nix, git, and jq). The root `overlay-stable.nix` also adds it to `pkgs.stable` without nightlies, as an allow-list: only `stable`, `beta`, `distRoot`, and wrapped `fromRustupToolchain` and `fromRustupToolchainFile`, which throw when the resulting toolchain is a nightly. Everything else, including anything rust-overlay adds later, is left out.
- Inputs `nixpkgs`, `nixpkgs-stable`, and `home-manager`: consumers follow them (`nixpkgs.follows = "my-nixpkgs/nixpkgs"`, `home-manager.follows = "my-nixpkgs/home-manager"`) instead of pinning their own, so keep them even if this repo stops using one.
- `overlay.nix`: calls every `pkgs/<name>/package.nix` with `callPackage`, then applies `overrides.nix`. `packages` and `checks` keep only the derivations, so `rust-bin` and `rustToolchainFor` are left out.
- `pkgs/<name>/package.nix`: a package that nixpkgs lacks. The directory name is the attribute name. No registration needed.
- `modules/nixos/<name>.nix`, `modules/home-manager/<name>.nix`: NixOS and home-manager modules, exported by hand in `flake.nix`. A module's default package is `pkgs.callPackage` on its `pkgs/<name>/package.nix`, so it works without the overlay. Add a sample config for each module to `modules/checks.nix`, which `nix flake check` evaluates and builds. Make it assert on the output (policies, files, flags), not only build.
- `overrides.nix`: changes to packages nixpkgs already has (`prev.<pkg>.override` / `overrideAttrs`), or replacements that wrap `prev.<pkg>`, such as `hledger-fmt`. Files an override reads live in `overrides/`. CI's update loop covers only `pkgs/`, so overrides follow nixpkgs through `nix flake update`.
- `overlay-stable.nix` (`overlays.stable`): exposes the `nixpkgs-stable` input as `pkgs.stable`, with `pkgs/rust-bin` but untouched by this repo's overlay. Bump its branch in `flake.nix` after each NixOS release.
- `.github/workflows/update.yml`: runs daily at 01:00 SAST (23:00 UTC), with a 90 minute job timeout. The Update step runs `nix flake update`, then each package's `update.sh` if it has one, else `nix-update`. After each commit it runs `nix flake check` and drops the commit if that fails. A failed `update.sh` keeps the entries it finished; a failed `nix-update` is reverted. The Push step is the only one with the token (checkout uses `persist-credentials: false`): it runs `git pull --rebase`, pushes any new commits, then fails the run, listing everything that failed. Only one run goes at a time: a scheduled run cancels any run in progress, and a manual run waits for it.

## Adding or overriding a package

- New package: create `pkgs/<name>/package.nix`, written like a nixpkgs `package.nix` (`{ lib, stdenv, fetchurl, ... }: ...`), with `pname`, `version`, and `meta` (`description`, `homepage`, `license`, `platforms`, `mainProgram`).
- Fetch sources so `nix-update` can bump them: a versioned URL or `fetchFromGitHub` with `rev`/`tag` built from `version`. If it can't, add an executable `update.sh` that updates the package's files and prints what changed, which CI runs instead (see `pkgs/rust-bin/`).
- CI builds every package on a GitHub runner, so prefer upstream release binaries over source builds that would exceed runner limits (Chromium-based browsers, for example).
- Override: add an entry to `overrides.nix`. Use `final` for dependencies and `prev` for the package being overridden.
- Only add what is missing or must differ from nixpkgs. Remove an entry once nixpkgs provides it.

## Commands

- `git add -N <new files>` first: flakes only see tracked files.
- List the recipes (format, evaluate, build, check, update): `nix develop -c just --list`. Run one with `nix develop -c just <recipe>`.
- With Nix 2.35, nix-update fails on flakes ([nix-update#687](https://github.com/Mic92/nix-update/issues/687)), so the dev shell and CI use one built against Nix 2.34, falling back to `pkgs.nix` if nixpkgs drops 2.34.
- Hashes: set `lib.fakeHash`, build, and copy the `got:` value. Never guess one.

## Conventions

- Commits follow Conventional Commits, scoped by package where it applies (`feat(helium): add package`, `fix(foo): ...`).
- Don't edit `flake.lock` by hand.
