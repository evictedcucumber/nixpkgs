bats_require_minimum_version 1.5.0

setup() {
  cd "$BATS_TEST_TMPDIR" || exit
  export HLEDGER_FMT=$BATS_TEST_TMPDIR/upstream
  upstream cat
}

# Makes the stub for the real hledger-fmt run $1.
upstream() {
  printf '#!%s\n%s\n' "$BASH" "$1" >"$HLEDGER_FMT"
  chmod +x "$HLEDGER_FMT"
}

# With the options writeShellApplication sets.
fmt() { bash -euo pipefail "$SCRIPT" "$@"; }

@test "aligns account comments across the whole file, counting characters" {
  printf 'account é  ; x\n\naccount abc  ; y\n' >a.journal
  run -2 fmt --no-diff a.journal
  [[ $output == $'account é    ; x\n\naccount abc  ; y' ]]
}

@test "collapses gaps in amounts but not in quoted commodities" {
  printf '  a  ZAR  2.28\n  b  "A  B"  1.00\n' >a.journal
  run -2 fmt --no-diff a.journal
  [[ $output == $'  a  ZAR 2.28\n  b  "A  B" 1.00' ]]
}

@test "leaves comment blocks alone" {
  printf 'comment\n  a  ZAR  2.28\nend comment\n' >a.journal
  run -0 fmt a.journal
  [[ -z $output ]]
}

@test "prints a diff and leaves the file alone by default" {
  printf '  a  ZAR  1.00\n' >a.journal
  cp a.journal before
  run -2 fmt a.journal
  [[ $output == *'-  a  ZAR  1.00'*'+  a  ZAR 1.00'* ]]
  cmp a.journal before
}

@test "--fix rewrites the file and keeps its mode" {
  printf '  a  ZAR  1.00\n' >a.journal
  chmod 640 a.journal
  run -2 fmt --fix a.journal
  [[ $(<a.journal) == '  a  ZAR 1.00' ]]
  [[ $(stat -c %a a.journal) == 640 ]]
  run -0 fmt --fix a.journal
  [[ -z $(find . -name '.hledger-fmt.*') ]]
}

@test "--fix keeps symlinks and hard links" {
  printf '  a  ZAR  1.00\n' >a.journal
  ln a.journal hard.journal
  ln -s a.journal soft.journal
  run -2 fmt --fix soft.journal
  [[ -L soft.journal && a.journal -ef hard.journal ]]
  [[ $(<hard.journal) == '  a  ZAR 1.00' ]]
}

@test "refuses to write when upstream drops text" {
  upstream 'sed "s/ZAR//"'
  printf '  a  ZAR 1.00\n' >a.journal
  cp a.journal before
  run -1 fmt --fix a.journal
  [[ $output == *'a.journal: left as it is'* ]]
  cmp a.journal before
}

@test "leaves the file alone when upstream fails" {
  upstream 'cat; exit 1'
  printf '  a  ZAR  1.00\n' >a.journal
  cp a.journal before
  run -1 fmt --fix a.journal
  [[ $output == *'a.journal: could not be formatted'* ]]
  cmp a.journal before
}

@test "--fix leaves a file that changed while being formatted" {
  upstream 'cat; echo "; new" >>a.journal'
  printf '  a  ZAR  1.00\n' >a.journal
  run -1 fmt --fix a.journal
  [[ $output == *'changed while being formatted'* ]]
  [[ $(<a.journal) == $'  a  ZAR  1.00\n; new' ]]
}

@test "searches directories for journals, skipping .git" {
  mkdir -p 'd/sub dir' d/.git
  for f in 'd/sub dir/a.journal' d/b.hledger d/c.j d/.git/d.journal d/e.txt; do
    printf '  a  ZAR  1.00\n' >"$f"
  done
  run -2 fmt --fix d
  [[ ${#lines[@]} == 3 ]]
  [[ $output == *d/b.hledger*d/c.j*'d/sub dir/a.journal'* ]]
}

@test "--exit-zero-on-changes exits 0" {
  run -0 fmt --exit-zero-on-changes --no-diff - <<<'  a  ZAR  1.00'
  [[ $output == '  a  ZAR 1.00' ]]
}

@test "rejects bad options and missing files" {
  run -64 fmt --nope
  run -66 fmt missing.journal
}
