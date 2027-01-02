#!/usr/bin/env bash
# Add Rust channel manifests (1.x.y or nightly-YYYY-MM-DD) to manifests.json.
# Without arguments, adds the current stable release and the latest nightly.
# Skips channels that fail, and exits 1 only if any did and none were added, since CI drops a failed update.
# Needs nix, curl, and jq.
set -euo pipefail

file="$(dirname "$(readlink -f "$0")")/manifests.json"
dist=https://static.rust-lang.org/dist
stable_re='^1\.[0-9]+\.[0-9]+$'
nightly_re='^nightly-[0-9]{4}-[0-9]{2}-[0-9]{2}$'
sri_re='^sha256-'

fetch() { curl -fsSL --proto '=https' --max-time 60 --retry 3 "$@"; }

failed=0
added=0
channels=("$@")
if [[ ${#channels[@]} -eq 0 ]]; then
  version=$(fetch "$dist/channel-rust-stable.toml" |
    awk '/^\[pkg\.rust\]$/ { found = 1; next } found && /^version/ { gsub(/"/, "", $3); print $3; found = 0 }') || version=
  if [[ $version =~ $stable_re ]]; then
    channels+=("$version")
  else
    echo "error: expected one stable version, got: '$version'" >&2
    failed=1
  fi
  date=$(fetch "$dist/channel-rust-nightly.toml" | awk -F'"' '/^date = / { print $2 }') || date=
  if [[ nightly-$date =~ $nightly_re ]]; then
    channels+=("nightly-$date")
  else
    echo "error: expected one nightly date, got: '$date'" >&2
    failed=1
  fi
fi

[[ -s $file ]] || echo '{}' >"$file"
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f -- "$tmp"' EXIT

for channel in "${channels[@]}"; do
  if [[ $channel =~ $nightly_re ]]; then
    url="$dist/${channel#nightly-}/channel-rust-nightly.toml"
  elif [[ $channel =~ $stable_re ]]; then
    url="$dist/channel-rust-$channel.toml"
  else
    echo "skipping unsupported channel: $channel" >&2
    failed=1
    continue
  fi
  if jq -e --arg c "$channel" 'has($c)' "$file" >/dev/null; then
    continue
  fi
  hash=$(nix store prefetch-file --json --hash-type sha256 "$url" | jq -r .hash) || hash=
  if [[ ! $hash =~ $sri_re ]]; then
    echo "skipping $channel: could not prefetch $url" >&2
    failed=1
    continue
  fi
  if jq -S --arg c "$channel" --arg h "$hash" '. + {($c): $h}' "$file" >"$tmp" && mv "$tmp" "$file"; then
    echo "$channel"
    added=1
  else
    echo "skipping $channel: could not update $file" >&2
    failed=1
  fi
done
if ((failed && ! added)); then
  exit 1
fi
