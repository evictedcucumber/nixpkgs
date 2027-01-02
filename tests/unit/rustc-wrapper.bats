bats_require_minimum_version 1.5.0

setup() {
  driver=$BATS_TEST_TMPDIR/driver
  # shellcheck disable=SC2016 # The stub expands these, not this test.
  printf '#!%s\n%s\n' "$BASH" 'printf "[%s]" "$@"; exit "${DRIVER_STATUS:-0}"' >"$driver"
  chmod +x "$driver"
  sed "s|@driver@|$driver|" "$SCRIPT" >"$BATS_TEST_TMPDIR/wrapper"
}

wrapper() { bash "$BATS_TEST_TMPDIR/wrapper" "$@"; }

@test "turns off rust-lld for the host" {
  run -0 wrapper 'my file.rs'
  [[ $output == '[-Clinker-features=-lld][my file.rs]' ]]
  run -0 wrapper --target x86_64-unknown-linux-gnu a.rs
  [[ $output == '[-Clinker-features=-lld][--target][x86_64-unknown-linux-gnu][a.rs]' ]]
}

@test "leaves other targets alone" {
  run -0 wrapper --target wasm32-unknown-unknown a.rs
  [[ $output == '[--target][wasm32-unknown-unknown][a.rs]' ]]
  run -0 wrapper --target=wasm32-unknown-unknown a.rs
  [[ $output == '[--target=wasm32-unknown-unknown][a.rs]' ]]
}

@test "finds the target in an argument file" {
  printf '%s\n' --target wasm32-unknown-unknown >"$BATS_TEST_TMPDIR/args"
  run -0 wrapper "@$BATS_TEST_TMPDIR/args"
  [[ $output == "[@$BATS_TEST_TMPDIR/args]" ]]
}

@test "keeps the rustc path that Cargo passes to clippy-driver first" {
  run -0 wrapper /bin/rustc a.rs
  [[ $output == '[/bin/rustc][-Clinker-features=-lld][a.rs]' ]]
}

@test "passes on the exit status" {
  export DRIVER_STATUS=3
  run -3 wrapper a.rs
}
