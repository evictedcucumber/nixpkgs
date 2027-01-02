bats_require_minimum_version 1.5.0

# Checks a journal with one posting, written exactly as $1.
check() {
  printf '2026-01-01 Shop\n%s\n' "$1" >"$BATS_TEST_TMPDIR/a.journal"
  run hledger-check-amounts "$BATS_TEST_TMPDIR/a.journal"
}

accepts() {
  local posting
  for posting in "$@"; do
    check "$posting"
    [[ $status == 0 && -z $output ]] || {
      echo "rejected: $posting: $output"
      return 1
    }
  done
}

rejects() {
  local posting
  for posting in "$@"; do
    check "$posting"
    [[ $status == 1 && $output == *"a.journal:2: bad amount"* ]] || {
      echo "accepted: $posting"
      return 1
    }
  done
}

@test "accepts currencies with two decimals" {
  accepts '  a  ZAR 1.00' '  a  ZAR 1 234 567.89' '  a  USD -12.34' $'\ta\tZAR 0.50'
}

@test "accepts units with four decimals" {
  accepts '  a  "STX40" 1 234.5678' '  a  ABC 0.0001'
}

@test "rejects badly written amounts" {
  rejects '  a  ZAR 1.0' '  a  ZAR 1234.00' '  a  ZAR 1,234.00' '  a  ZAR 01.00' '  a  1.00 ZAR' \
    '  a  ZAR 1.0000' '  a  "STX40" 1.00' '  a  5'
}

@test "checks prices and balance assertions too" {
  accepts '  a  "STX40" 1.0000 @ ZAR 10.00' '  a  "STX40" 1.0000 @@ ZAR 10.00 ==* ZAR 5.00' '  a  = ZAR 1.00'
  rejects '  a  "STX40" 1.0000 @ ZAR 10' '  a  ZAR 1.00 = ZAR 1'
}

@test "ignores comments, status markers, missing amounts and multipliers" {
  accepts '  a  ZAR 1.00 ; ZAR 1' '  ; a  5' '  ! a b  ZAR 1.00' '  a' '  a  *0.5'
}

@test "checks a last line without a newline" {
  printf '2026-01-01 Shop\n  a  5' >"$BATS_TEST_TMPDIR/a.journal"
  run -1 hledger-check-amounts "$BATS_TEST_TMPDIR/a.journal"
}

@test "reports an unreadable file and still checks the rest" {
  printf '  a  5\n' >"$BATS_TEST_TMPDIR/a.journal"
  run -1 hledger-check-amounts missing.journal "$BATS_TEST_TMPDIR/a.journal"
  [[ $output == *'missing.journal: cannot read file'* ]]
  [[ $output == *"a.journal:1: bad amount '5'"* ]]
}
