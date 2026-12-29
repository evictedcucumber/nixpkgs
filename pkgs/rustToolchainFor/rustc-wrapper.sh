#!/usr/bin/env bash
# Runs rustc or clippy-driver, linking x86_64-unknown-linux-gnu code through cc's linker, whose nixpkgs wrapper sets the rpath, instead of the bundled rust-lld.
set -euo pipefail

# Cargo passes long command lines as @file, with one argument per line.
args=()
for arg in "$@"; do
  if [[ $arg == @* && -f ${arg#@} ]]; then
    mapfile -t -O "${#args[@]}" args <"${arg#@}"
  else
    args+=("$arg")
  fi
done

target=x86_64-unknown-linux-gnu
next_is_target=
for arg in "${args[@]}"; do
  if [[ -n $next_is_target ]]; then
    target=$arg
    next_is_target=
  elif [[ $arg == --target ]]; then
    next_is_target=1
  elif [[ $arg == --target=* ]]; then
    target=${arg#--target=}
  fi
done

# Cargo passes clippy-driver the path to rustc, which must stay first.
rustc=()
if [[ ${1-} == rustc || ${1-} == */rustc ]]; then
  rustc=("$1")
  shift
fi
if [[ $target == x86_64-unknown-linux-gnu ]]; then
  set -- -Clinker-features=-lld "$@"
fi
exec "@driver@" "${rustc[@]}" "$@"
