# Run rustc-wrapper.sh around a stub rustc and check when it adds the linker flag.
pkgs:
pkgs.runCommand "rustc-wrapper-check" { } ''
  substitute ${../../pkgs/rustToolchainFor/rustc-wrapper.sh} rustc \
    --replace-fail @rustc@ ${pkgs.writeShellScript "rustc" ''printf '[%s]' "$@"''} \
    --replace-fail @flag@ -Cflag

  expect() {
    local want=$1 got
    shift
    got=$(bash rustc "$@")
    [[ $got == "$want" ]] || { echo "expected $want, got $got" >&2; exit 1; }
  }

  expect '[-Cflag][a b.rs]' 'a b.rs'
  expect '[-Cflag][--target][x86_64-unknown-linux-gnu]' --target x86_64-unknown-linux-gnu
  expect '[-Cflag][--target=x86_64-unknown-linux-gnu]' --target=x86_64-unknown-linux-gnu
  expect '[--target][wasm32-unknown-unknown]' --target wasm32-unknown-unknown
  expect '[--target=wasm32-unknown-unknown]' --target=wasm32-unknown-unknown
  touch $out
''
