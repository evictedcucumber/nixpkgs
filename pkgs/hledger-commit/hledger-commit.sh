# Commit the ledger journals with a generated Conventional Commits message.

usage() {
  cat <<'EOF'
Usage: hledger-commit
Stage and commit the changed ledger journals (main.journal, accounts.journal,
commodities.journal, journals/ and prices/) with a generated message.
Other staged files are left out of the commit.
EOF
}

case ${1-} in
  '') ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

cd -- "$(git rev-parse --show-toplevel)" || exit
ledger=(main.journal accounts.journal commodities.journal 'journals/*.journal' 'prices/*.journal')
# Expand to existing files: git add errors on a pathspec that matches nothing.
mapfile -t pathspec < <(git ls-files --cached --others --exclude-standard -- "${ledger[@]}")
if ((${#pathspec[@]})); then
  git add -A -- "${pathspec[@]}"
fi

# --no-renames lists the old path of a rename too, so the commit removes it.
mapfile -t files < <(git diff --cached --name-only --no-renames -- "${ledger[@]}")
if ((${#files[@]} == 0)); then
  echo 'hledger-commit: no ledger changes' >&2
  exit 0
fi
diff=$(git diff --cached -U0 --no-color --find-renames -- "${files[@]}")

date_re='[0-9]{4}[-/.][0-9]{1,2}[-/.][0-9]{1,2}([[:space:]]|$)'
type=chore
adds=() removes=() updates=() removed=()

# Prints what identifies each entry matching $2 on the diff lines marked $1 (+ or -),
# leaving out comments, transaction status, prices and commodity formats.
keys() {
  grep -E -e "^[$1]($2)" <<<"$diff" |
    sed -E 's/^.//; s/[[:space:]]+;.*//; s/[[:space:]]+$//
      s/^([0-9][^[:space:]]*)[[:space:]]+[*!][[:space:]]+/\1 /
      s/^((P +[^ ]+|commodity) +("[^"]*"|[^ ]+)).*/\1/' |
    LC_ALL=C sort || true
}

# Prints "$1 $2", or "$1 $3" when $1 isn't 1.
count() {
  if (($1 == 1)); then printf '%s %s' "$1" "$2"; else printf '%s %s' "$1" "$3"; fi
}

# Counts entries whose line matches $3 into adds, removes or updates.
summarise() {
  local singular=$1 plural=$2 re=$3 new old both
  mapfile -t new < <(LC_ALL=C comm -13 <(keys - "$re") <(keys + "$re"))
  mapfile -t old < <(LC_ALL=C comm -23 <(keys - "$re") <(keys + "$re"))
  mapfile -t both < <(LC_ALL=C comm -12 <(keys - "$re") <(keys + "$re"))
  if ((${#new[@]})); then
    adds+=("$(count ${#new[@]} "$singular" "$plural")")
    type=feat
  fi
  if ((${#old[@]})); then
    removes+=("$(count ${#old[@]} "$singular" "$plural")")
    removed+=("${old[@]/#/- removed }")
  fi
  if ((${#both[@]})); then
    updates+=("$(count ${#both[@]} "$singular" "$plural")")
  fi
}

# Prints "a", "a and b" or "a, b and c".
join() {
  local last=${*: -1} list
  (($# == 1)) && printf '%s' "$1" && return
  printf -v list '%s, ' "${@:1:$#-1}"
  printf '%s and %s' "${list%, }" "$last"
}

summarise transaction transactions "$date_re"
summarise account accounts 'account '
summarise commodity commodities 'commodity '
summarise price prices 'P '

parts=()
((${#adds[@]})) && parts+=("add $(join "${adds[@]}")")
((${#removes[@]})) && parts+=("remove $(join "${removes[@]}")")
((${#updates[@]})) && parts+=("update $(join "${updates[@]}")")
summary='update ledger'
if ((${#parts[@]})); then
  printf -v summary '%s, ' "${parts[@]}"
  summary=${summary%, }
fi

scope=
if ((${#files[@]} == 1)); then
  scope=$(basename -- "${files[0]}" .journal)
  scope="($scope)"
fi

mapfile -t entries < <(grep -E -e "^\+($date_re|account |commodity |P )" <<<"$diff" |
  sed -E 's/^\+/- /; s/[[:space:]]+;.*//' || true)
entries=("${removed[@]}" "${entries[@]}")
max_entries=20
if ((${#entries[@]} > max_entries)); then
  entries=("${entries[@]:0:max_entries}" "- and $((${#entries[@]} - max_entries)) more")
fi
printf -v body '%s\n' "${entries[@]}"
body=${body%$'\n'}

args=(-m "$type$scope: $summary")
[[ -n $body ]] && args+=(-m "$body")
git commit "${args[@]}" -- "${files[@]}"
