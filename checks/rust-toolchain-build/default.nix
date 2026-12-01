# Build the latest stable toolchain with common components, then use each on a small crate.
pkgs:
pkgs.runCommandCC "rust-toolchain-build" { nativeBuildInputs = [ (pkgs.rustToolchainFor ./.) ]; } ''
  export HOME=$TMPDIR
  cargo new --vcs none hello
  cd hello
  cargo build --offline
  [ "$(./target/debug/hello)" = "Hello, world!" ]
  cargo clippy --offline -- -D warnings
  cargo fmt --check
  rust-analyzer analysis-stats .
  sysroot=$(rustc --print sysroot)
  [ -d "$sysroot/lib/rustlib/src/rust/library/std" ]
  [ -f "$sysroot/share/doc/rust/html/index.html" ]
  touch $out
''
