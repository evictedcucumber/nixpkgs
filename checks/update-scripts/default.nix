# Run each update.sh offline, with stubs for the commands that use the network.
pkgs:
let
  rev = "0123456789abcdef0123456789abcdef01234567";
  stubs = [
    (pkgs.writeShellScriptBin "nix" ''
      [[ $* != *1.0.0* ]] || exit 1
      echo '{"hash":"sha256-stub"}'
    '')
    (pkgs.writeShellScriptBin "curl" ''
      case ''${*: -1} in
        */channel-rust-stable.toml) printf '[pkg.cargo]\nversion = "0.1.0 (x)"\n[pkg.rust]\nversion = "1.99.0 (x)"\n' ;;
        */channel-rust-nightly.toml) printf 'date = "2030-01-02"\n' ;;
        *) exit 1 ;;
      esac
    '')
    (pkgs.writeShellScriptBin "git" ''printf '%s\trefs/heads/master\n' "$STUB_REV"'')
  ];
in
pkgs.runCommand "update-scripts-check" { nativeBuildInputs = [ pkgs.jq ] ++ stubs; } ''
  expect() {
    local want_status=$1 want=$2 status=0 got
    shift 2
    got=$(bash "$@") || status=$?
    [[ $status == "$want_status" && $got == "$want" ]] || {
      echo "expected exit $want_status and '$want', got exit $status and '$got': $*" >&2
      exit 1
    }
  }

  cp ${../../pkgs/rustToolchainFor/update.sh} rust-toolchain.sh
  expect 0 $'1.99.0\nnightly-2030-01-02' rust-toolchain.sh
  expect 0 "" rust-toolchain.sh
  expect 1 1.98.0 rust-toolchain.sh nightly-bad 1.0.0 1.98.0
  jq -e '. == {"1.98.0": "sha256-stub", "1.99.0": "sha256-stub", "nightly-2030-01-02": "sha256-stub"}' manifests.json

  cp ${../../pkgs/rust-bin/update.sh} rust-bin.sh
  echo '{"rev": "old", "hash": "old"}' >source.json
  STUB_REV=bad expect 1 "" rust-bin.sh
  jq -e '.rev == "old"' source.json
  export STUB_REV=${rev}
  expect 0 ${builtins.substring 0 7 rev} rust-bin.sh
  jq -e '. == {"rev": "${rev}", "hash": "sha256-stub"}' source.json
  expect 0 "" rust-bin.sh
  touch $out
''
