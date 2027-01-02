set shell := ["bash", "-euo", "pipefail", "-c"]
set positional-arguments

# List recipes
default:
    @just --list

# Format all Nix files
fmt:
    nix fmt .

# Evaluate every output without building
eval:
    nix flake check --no-build

# Build one package
build name:
    nix build ".#$1" --no-link -L

# Run one test suite, such as unit-hledger-fmt
test name:
    nix build ".#checks.x86_64-linux.$1" --no-link -L

# Build everything and run all the tests
check:
    nix flake check -L

# Bump one package that has no update.sh
update name:
    nix-update --flake "$1"
