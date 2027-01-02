# rust-overlay's `rust-bin`, from the oxalica/rust-overlay commit pinned in source.json.
{
  lib,
  pkgs,
}: let
  source = lib.importJSON ./source.json;
  overlay = import (
    builtins.fetchTarball {
      url = "https://github.com/oxalica/rust-overlay/archive/${source.rev}.tar.gz";
      sha256 = source.hash;
    }
  );
in
  # `prev` is empty so the overlay builds a fresh `rust-bin` instead of extending this one.
  lib.fix (rust-bin: (overlay (pkgs // {inherit rust-bin;}) {}).rust-bin)
