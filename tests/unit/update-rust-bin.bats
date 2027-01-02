bats_require_minimum_version 1.5.0

old=1111111111111111111111111111111111111111
new=2222222222222222222222222222222222222222

setup() {
  cd "$BATS_TEST_TMPDIR" || exit
  cp "$SCRIPT" update.sh
  printf '{"hash":"sha256-old","rev":"%s"}\n' "$old" >source.json
  cp source.json before
  mkdir bin
  PATH=$PWD/bin:$PATH
  stub git "printf '$new\trefs/heads/master\n'"
  stub nix "echo '{\"hash\":\"sha256-new\"}'"
}

# Puts a command named $1 that runs $2 first on PATH.
stub() {
  printf '#!%s\n%s\n' "$BASH" "$2" >"bin/$1"
  chmod +x "bin/$1"
}

unchanged() {
  cmp source.json before
  [[ -z $(find . -name 'source.json.*') ]]
}

@test "pins a new commit and prints its short rev" {
  run -0 bash update.sh
  [[ $output == 2222222 ]]
  [[ $(jq -c . source.json) == "{\"hash\":\"sha256-new\",\"rev\":\"$new\"}" ]]
}

@test "prints nothing when already up to date" {
  stub git "printf '$old\trefs/heads/master\n'"
  stub nix 'exit 1'
  run -0 bash update.sh
  [[ -z $output ]]
  unchanged
}

@test "fails on an unexpected rev" {
  stub git 'echo oops'
  run -1 bash update.sh
  [[ $output == *'unexpected rev'* ]]
  unchanged
}

@test "fails on an unexpected hash" {
  stub nix 'echo "{}"'
  run -1 bash update.sh
  [[ $output == *'unexpected hash'* ]]
  unchanged
}

@test "fails when the download fails" {
  stub nix 'exit 1'
  run ! bash update.sh
  unchanged
}
