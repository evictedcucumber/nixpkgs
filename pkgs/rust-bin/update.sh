#!/usr/bin/env bash
# Pin source.json to the latest oxalica/rust-overlay commit and print its short rev if it changed.
# Needs nix, git, and jq.
set -euo pipefail

file="$(dirname "$(readlink -f "$0")")/source.json"
rev_re='^[0-9a-f]{40}$'
sri_re='^sha256-'

rev=$(timeout 60 git ls-remote https://github.com/oxalica/rust-overlay refs/heads/master | cut -f1)
if [[ ! $rev =~ $rev_re ]]; then
  echo "error: unexpected rev: '$rev'" >&2
  exit 1
fi
if [[ $rev == "$(jq -r .rev "$file")" ]]; then
  exit 0
fi
hash=$(nix store prefetch-file --json --unpack --hash-type sha256 \
  "https://github.com/oxalica/rust-overlay/archive/$rev.tar.gz" | jq -r .hash)
if [[ ! $hash =~ $sri_re ]]; then
  echo "error: unexpected hash: '$hash'" >&2
  exit 1
fi
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f -- "$tmp"' EXIT
jq -S --arg r "$rev" --arg h "$hash" '.rev = $r | .hash = $h' "$file" >"$tmp"
mv "$tmp" "$file"
printf '%s\n' "${rev:0:7}"
