#!/usr/bin/env bash
# Runs rustc, linking x86_64-unknown-linux-gnu code through cc's linker, whose nixpkgs wrapper sets the rpath, instead of the bundled rust-lld.
set -euo pipefail

target=x86_64-unknown-linux-gnu
next_is_target=
for arg in "$@"; do
  if [[ -n $next_is_target ]]; then
    target=$arg
    next_is_target=
  elif [[ $arg == --target ]]; then
    next_is_target=1
  elif [[ $arg == --target=* ]]; then
    target=${arg#--target=}
  fi
done

if [[ $target == x86_64-unknown-linux-gnu ]]; then
  set -- -Clinker-features=-lld "$@"
fi
exec "@rustc@" "$@"
