bats_require_minimum_version 1.5.0

setup() {
  export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
  export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
  cd "$BATS_TEST_TMPDIR" || exit
  git init --quiet --initial-branch=main
  git commit --quiet --allow-empty --message=init
}

message() { git log -1 --format=%B; }
committed() { git show --format= --name-only; }

# Commits a main.journal with one transaction.
commit_shop() {
  printf '2026-01-01 Shop\n  a  ZAR 1.00\n  b\n' >main.journal
  hledger-commit
}

@test "describes new entries across files" {
  mkdir journals prices
  printf 'account assets:bank  ; type: A\n' >accounts.journal
  printf 'commodity ZAR 1 000.00\n' >commodities.journal
  printf '2026-01-01 * Shop  ; note\n  a  ZAR 1.00\n  b\n\n2026-01-02 Work\n  a  ZAR 1.00\n  b\n' >journals/2026.journal
  printf 'P 2026-01-01 USD ZAR 18.00\n' >prices/usd.journal
  hledger-commit
  [[ $(message) == 'feat: add 2 transactions, 1 account, 1 commodity and 1 price

- account assets:bank
- commodity ZAR 1 000.00
- 2026-01-01 * Shop
- 2026-01-02 Work
- P 2026-01-01 USD ZAR 18.00' ]]
}

@test "describes a status change as an update" {
  commit_shop
  sed -i 's/Shop/* Shop/' main.journal
  hledger-commit
  [[ $(message) == $'chore(main): update 1 transaction\n\n- 2026-01-01 * Shop' ]]
}

@test "describes removed entries, even in a deleted file" {
  commit_shop
  rm main.journal
  hledger-commit
  [[ $(message) == $'chore(main): remove 1 transaction\n\n- removed 2026-01-01 Shop' ]]
  [[ $(committed) == main.journal ]]
}

@test "falls back to a general message" {
  commit_shop
  sed -i 's/1.00/2.00/' main.journal
  hledger-commit
  [[ $(message) == 'chore(main): update ledger' ]]
}

@test "lists at most 20 entries" {
  for day in {01..22}; do
    printf '2026-01-%s Shop\n  a  ZAR 1.00\n  b\n\n' "$day"
  done >main.journal
  hledger-commit
  [[ $(message | grep -c '^- 2026') == 20 ]]
  [[ $(message | sed '/^$/d' | tail -n 1) == '- and 2 more' ]]
}

@test "leaves other files out, staged or not" {
  echo staged >staged.txt
  echo untracked >other.journal
  git add staged.txt
  commit_shop
  [[ $(committed) == main.journal ]]
  [[ $(git status --porcelain) == $'A  staged.txt\n?? other.journal' ]]
}

@test "works from a subdirectory" {
  mkdir sub
  printf '2026-01-01 Shop\n' >main.journal
  (cd sub && hledger-commit)
  [[ $(committed) == main.journal ]]
}

@test "commits nothing without ledger changes" {
  echo other >other.txt
  run -0 hledger-commit
  [[ $output == *'no ledger changes' ]]
  [[ $(git rev-list --count HEAD) == 1 ]]
}

@test "rejects arguments" {
  run -2 hledger-commit --nope
}
