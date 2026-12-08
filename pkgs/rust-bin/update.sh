#!/usr/bin/env bash
# Pin source.json to the latest oxalica/rust-overlay commit and print its short rev if it changed.
# Needs nix, curl, and jq.
set -euo pipefail

file="$(dirname "$(readlink -f "$0")")/source.json"

rev=$(curl -fsSL https://api.github.com/repos/oxalica/rust-overlay/commits/master | jq -r .sha)
if [[ $rev == "$(jq -r .rev "$file")" ]]; then
  exit 0
fi
hash=$(nix store prefetch-file --json --unpack --hash-type sha256 \
  "https://github.com/oxalica/rust-overlay/archive/$rev.tar.gz" | jq -r .hash)
jq -S --arg r "$rev" --arg h "$hash" '.rev = $r | .hash = $h' "$file" >"$file.tmp"
mv "$file.tmp" "$file"
printf '%s\n' "${rev:0:7}"
