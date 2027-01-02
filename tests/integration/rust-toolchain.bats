bats_require_minimum_version 1.5.0

setup() {
  mkdir -p "$BATS_TEST_TMPDIR/hello/src"
  cd "$BATS_TEST_TMPDIR/hello" || exit
  printf '[package]\nname = "hello"\nversion = "0.1.0"\nedition = "2021"\n' >Cargo.toml
  printf 'fn main() {\n    println!("cargo::rerun-if-changed=build.rs");\n}\n' >build.rs
  # zlib is only found at run time if the nixpkgs cc wrapper set the rpath.
  cat >src/main.rs <<'RUST'
#[link(name = "z")]
extern "C" {
    fn zlibVersion() -> *const std::ffi::c_char;
}

fn main() {
    let version = unsafe { std::ffi::CStr::from_ptr(zlibVersion()) };
    println!("zlib {}", version.to_str().unwrap());
}
RUST
}

@test "cargo builds a program that finds its libraries" {
  cargo build --offline
  run -0 target/debug/hello
  [[ $output == 'zlib '* ]]
}

@test "clippy and rustfmt pass on a project with a build script" {
  cargo clippy --offline -- --deny warnings
  cargo fmt --check
}
