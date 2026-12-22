# Run the hledger-fmt override on a sample journal, in each mode.
pkgs:
let
  unformatted = pkgs.writeText "unformatted.journal" ''
    account assets:bank  ; one

    account expenses:food:groceries  ; two

    comment
        a  ZAR  2.28
    end comment

    2026-01-01 shop
        expenses:food  ZAR  2.28
        assets:bank
  '';
  formatted = pkgs.writeText "formatted.journal" ''
    account assets:bank              ; one

    account expenses:food:groceries  ; two

    comment
        a  ZAR  2.28
    end comment

    2026-01-01 shop
        expenses:food  ZAR 2.28
        assets:bank
  '';
  failingCat = pkgs.writeShellScriptBin "cat" "exit 1";
in
pkgs.runCommand "hledger-fmt-check" { nativeBuildInputs = [ pkgs.hledger-fmt ]; } ''
  expect() {
    local want=$1 got=0
    shift
    "$@" || got=$?
    [[ $got == "$want" ]] || { echo "expected exit $want, got $got: $*" >&2; exit 1; }
  }

  expect 2 hledger-fmt --no-diff - <${unformatted} >stdout
  diff ${formatted} stdout
  expect 0 hledger-fmt --no-diff - <${formatted} >stdout
  diff ${formatted} stdout
  expect 0 hledger-fmt --exit-zero-on-changes ${unformatted} >stdout
  grep -Fx -- '+    expenses:food  ZAR 2.28' stdout

  mkdir -p "books/my year" books/.git
  install -m 640 ${unformatted} "books/my year/a.journal"
  install -m 640 ${unformatted} books/notes.txt
  install -m 640 ${unformatted} books/.git/b.journal
  expect 2 hledger-fmt --fix books
  diff ${formatted} "books/my year/a.journal"
  [[ $(stat -c %a "books/my year/a.journal") == 640 ]]
  diff ${unformatted} books/notes.txt
  diff ${unformatted} books/.git/b.journal
  expect 0 hledger-fmt --fix books

  # A failed write, such as on a full disk, leaves the journal and no temp file.
  mkdir full
  install -m 640 ${unformatted} full/a.journal
  PATH=${failingCat}/bin:$PATH expect 1 hledger-fmt --fix full
  diff ${unformatted} full/a.journal
  [[ $(ls -A full) == a.journal ]]

  expect 64 hledger-fmt --unknown
  expect 66 hledger-fmt missing.journal
  touch $out
''
