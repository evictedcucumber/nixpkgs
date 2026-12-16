# hledger-fmt, plus two changes: inline comments on `account` directives are
# aligned to a single column across the whole file instead of per block, and
# runs of spaces inside a posting's amount are collapsed first, since upstream
# misreads them (`acct  ZAR  2.28` becomes `acctZAR  2.28`).
# Accepts only --fix, --no-diff, --exit-zero-on-changes, -h, -V and paths (or -
# for stdin); rejects other options. $HLEDGER_FMT is the real binary.

fix=0
show_diff=1
exit_zero=0
paths=()
for arg in "$@"; do
  case $arg in
    --fix) fix=1 ;;
    --no-diff) show_diff=0 ;;
    --exit-zero-on-changes) exit_zero=1 ;;
    -h | --help | -V | --version) exec "$HLEDGER_FMT" "$arg" ;;
    -) paths+=("$arg") ;;
    -*)
      echo "hledger-fmt: unsupported option: $arg" >&2
      exit 64
      ;;
    *) paths+=("$arg") ;;
  esac
done

journals() {
  find "$1" \( -name .git -o -name .direnv \) -prune -o -type f \
    \( -name '*.journal' -o -name '*.hledger' -o -name '*.j' \) -print | sort
}

files=()
for p in "${paths[@]:-.}"; do
  if [[ -d $p ]]; then
    mapfile -t -O "${#files[@]}" files < <(journals "$p")
  else
    if [[ $p != - && ! -f $p ]]; then
      echo "hledger-fmt: $p: no such file" >&2
      exit 66
    fi
    files+=("$p")
  fi
done

collapse_amount_gaps() {
  awk '
    /^comment[ \t]*$/ { in_comment = 1 }
    /^end comment[ \t]*$/ { in_comment = 0 }
    !in_comment && match($0, /^([ \t]+[^ \t;]([^ \t]| [^ \t])*)(  +|\t[ \t]*)([^;]*[^; \t])(.*)$/, m) {
      amount = m[4]
      gsub(/[ \t][ \t]+|\t/, " ", amount)
      print m[1] m[3] amount m[5]
      next
    }
    { print }'
}

align_account_comments() {
  awk '
    function parse(line, m) {
      if (match(line, /^(account +[^ \t]([^ \t]| [^ \t])*)(  +|\t[ \t]*)(;.*)$/, m)) {
        head = m[1]; tail = m[4]; return 1
      }
      return 0
    }
    { lines[NR] = $0; if (parse($0) && length(head) > width) width = length(head) }
    END {
      for (i = 1; i <= NR; i++) {
        if (parse(lines[i])) printf "%-*s  %s\n", width, head, tail
        else print lines[i]
      }
    }'
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

changed=0
for f in "${files[@]}"; do
  src=$f
  if [[ $f == - ]]; then
    src=$tmp/stdin
    cat >"$src"
  fi
  if [[ -s $src ]]; then
    collapse_amount_gaps <"$src" |
      "$HLEDGER_FMT" --no-diff --exit-zero-on-changes - |
      align_account_comments >"$tmp/out"
  else
    : >"$tmp/out"
  fi

  same=1
  cmp -s "$src" "$tmp/out" || same=0
  ((same)) || changed=1

  if ((fix)) && [[ $f != - ]]; then
    if ((!same)); then
      new=$(mktemp -- "$(dirname -- "$f")/.hledger-fmt.XXXXXX")
      chmod --reference="$f" -- "$new"
      cat "$tmp/out" >"$new"
      mv -- "$new" "$f"
    fi
  elif ((!show_diff)); then
    cat "$tmp/out"
  elif ((!same)); then
    diff -u --label "$f" --label "$f" "$src" "$tmp/out" || true
  fi
done

if ((changed && !exit_zero)); then
  exit 2
fi
