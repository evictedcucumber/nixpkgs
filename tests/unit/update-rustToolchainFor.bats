bats_require_minimum_version 1.5.0

setup() {
  cd "$BATS_TEST_TMPDIR" || exit
  cp "$SCRIPT" update.sh
  printf '{\n  "1.85.0": "sha256-old"\n}\n' >manifests.json
  cp manifests.json before
  mkdir bin
  PATH=$PWD/bin:$PATH
  # shellcheck disable=SC2016 # The stub expands these, not this test.
  stub nix 'echo "${@: -1}" >>urls; echo "{\"hash\":\"sha256-new\"}"'
  # shellcheck disable=SC2016 # As above.
  stub curl 'case ${@: -1} in
    */channel-rust-stable.toml) printf "[pkg.cargo]\nversion = \"0.9.0 (a)\"\n[pkg.rust]\nversion = \"1.200.0 (b)\"\n" ;;
    */channel-rust-nightly.toml) printf "date = \"2030-01-02\"\n" ;;
  esac'
}

# Puts a command named $1 that runs $2 first on PATH.
stub() {
  printf '#!%s\n%s\n' "$BASH" "$2" >"bin/$1"
  chmod +x "bin/$1"
}

unchanged() {
  cmp manifests.json before
  [[ -z $(find . -name 'manifests.json.*') ]]
}

@test "adds the latest stable and nightly by default" {
  run -0 bash update.sh
  [[ $output == $'1.200.0\nnightly-2030-01-02' ]]
  [[ $(jq -r 'keys | join(" ")' manifests.json) == '1.200.0 1.85.0 nightly-2030-01-02' ]]
  [[ $(<urls) == 'https://static.rust-lang.org/dist/channel-rust-1.200.0.toml
https://static.rust-lang.org/dist/2030-01-02/channel-rust-nightly.toml' ]]
}

@test "adds a named channel and keeps the others" {
  run -0 bash update.sh 1.86.0
  [[ $output == 1.86.0 ]]
  [[ $(jq -c . manifests.json) == '{"1.85.0":"sha256-old","1.86.0":"sha256-new"}' ]]
}

@test "skips a channel it already has" {
  run -0 bash update.sh 1.85.0
  [[ -z $output && ! -e urls ]]
  unchanged
}

@test "exits 0 when only some channels fail" {
  run -0 --separate-stderr bash update.sh beta 1.86.0
  [[ $output == 1.86.0 ]]
  # shellcheck disable=SC2154 # Set by run --separate-stderr.
  [[ $stderr == *'unsupported channel: beta'* ]]
}

@test "exits 1 and changes nothing when every channel fails" {
  stub nix 'exit 1'
  run -1 bash update.sh 1.86.0 '1.87.0; rm'
  unchanged
}

@test "exits 1 when the latest versions can't be found" {
  stub curl 'exit 22'
  run -1 bash update.sh
  [[ $output == *'expected one stable version'*'expected one nightly date'* ]]
  unchanged
}
