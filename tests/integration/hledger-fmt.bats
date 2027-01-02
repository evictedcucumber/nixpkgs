bats_require_minimum_version 1.5.0

setup() {
  cd "$BATS_TEST_TMPDIR" || exit
  cat >main.journal <<'JOURNAL'
account assets:bank  ; type: A

account assets:shares:broker  ; type: A

2026-01-01 * Buy shares
  assets:shares:broker  "STX40" 7.3800 @ ZAR 10.00
  assets:bank  ZAR  -73.80 = ZAR -73.80
JOURNAL
}

@test "the installed command is the wrapper" {
  run -0 hledger-fmt --help
  [[ $output == *--exit-zero-on-changes* ]]
  run -0 hledger-fmt --version
}

@test "formats a journal once, without changing what hledger reads" {
  before=$(hledger -f main.journal print --explicit)
  run -2 hledger-fmt --fix main.journal
  grep -Fx 'account assets:bank           ; type: A' main.journal
  [[ $(hledger -f main.journal print --explicit) == "$before" ]]
  run -0 hledger-fmt main.journal
}
