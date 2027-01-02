# Wraps hledger-fmt ($HLEDGER_FMT) to change four things:
# - Inline comments on `account` directives align across the whole file, not per block.
# - Runs of spaces in a posting's amount are collapsed first, since upstream
#   misreads them (`acct  ZAR  2.28` becomes `acctZAR  2.28`).
# - The space between a quoted commodity and its quantity (`"STX40" 7.38`) is hidden
#   from upstream as \001, since it misaligns such amounts and can drop assertions.
# - Output that differs from the journal in more than whitespace is refused, since
#   upstream drops some text (`acct  5` becomes `acct`).

usage() {
  cat <<'EOF'
Format hledger journals. Prints a diff unless told otherwise.

Usage: hledger-fmt [OPTIONS] [--] [PATH]...

PATH is a journal, a directory to search for .journal, .hledger and .j files,
or - for stdin. Defaults to the current directory. Symlinks inside a directory
are skipped.

Options:
  --fix                   Rewrite the files in place, naming each one on stderr
                          (stdin is printed formatted)
  --no-diff               Print the formatted journals instead of a diff
  --exit-zero-on-changes  Exit 0 even if a journal needed formatting
  -h, --help              Print this help
  -V, --version           Print the version

Exit status: 0 already formatted, 1 a journal could not be formatted (it is left
as it was), 2 a journal needed formatting, 64 bad option, 66 no such file.
EOF
}

fix=0
show_diff=1
exit_zero=0
paths=()
while (($#)); do
  case $1 in
    --fix) fix=1 ;;
    --no-diff) show_diff=0 ;;
    --exit-zero-on-changes) exit_zero=1 ;;
    -h | --help)
      usage
      exit
      ;;
    -V | --version) exec "$HLEDGER_FMT" --version ;;
    --)
      shift
      paths+=("$@")
      break
      ;;
    -?*)
      echo "hledger-fmt: unsupported option: $1" >&2
      exit 64
      ;;
    *) paths+=("$1") ;;
  esac
  shift
done
((${#paths[@]})) || paths=(.)

tmp=$(mktemp -d)
new=
trap 'rm -rf -- "$tmp" ${new:+"$new"}' EXIT

failed=0
fail() {
  echo "hledger-fmt: $1" >&2
  failed=1
}

files=()
for p in "${paths[@]}"; do
  [[ $p != -?* ]] || p=./$p
  if [[ -d $p ]]; then
    find -H "$p" \( -name .git -o -name .direnv \) -prune -o -type f \
      \( -name '*.journal' -o -name '*.hledger' -o -name '*.j' \) -print0 >"$tmp/found" ||
      fail "$p: could not search all of it"
    sort -z -o "$tmp/found" "$tmp/found"
    mapfile -d '' -t -O "${#files[@]}" files <"$tmp/found"
  elif [[ $p == - || -e $p ]]; then
    files+=("$p")
  else
    echo "hledger-fmt: $p: no such file" >&2
    exit 66
  fi
done

# Text in quotes, such as a commodity name, is left alone.
collapse_amount_gaps() {
  awk '
    function collapse(text,  out) {
      while (match(text, /"[^"]*"/)) {
        out = out gensub(/[ \t]+/, " ", "g", substr(text, 1, RSTART - 1)) substr(text, RSTART, RLENGTH)
        text = substr(text, RSTART + RLENGTH)
      }
      return out gensub(/[ \t]+/, " ", "g", text)
    }
    /^comment[ \t\r]*$/ { in_comment = 1 }
    /^end comment[ \t\r]*$/ { in_comment = 0 }
    !in_comment && match($0, /^([ \t]+[^ \t;]([^ \t]| [^ \t])*)(  +|\t[ \t]*)(([^;"]|"[^"]*")*([^; \t"]|"[^"]*"))(.*)$/, m) {
      amount = gensub(/("[^"]*") (-?[0-9])/, "\\1\001\\2", "g", collapse(m[4]))
      print m[1] m[3] amount m[7]
      next
    }
    { print }'
}

# The UTF-8 locale makes awk count characters, not bytes.
align_account_comments() {
  LC_ALL=C.UTF-8 awk '
    /^comment[ \t\r]*$/ { in_comment = 1 }
    /^end comment[ \t\r]*$/ { in_comment = 0 }
    { lines[NR] = $0 }
    !in_comment && match($0, /^(account +[^ \t]([^ \t]| [^ \t])*)(  +|\t[ \t]*)(;.*)$/, m) {
      head[NR] = m[1]
      tail[NR] = m[4]
      if (length(m[1]) > width) width = length(m[1])
    }
    END {
      for (i = 1; i <= NR; i++) {
        if (i in head) printf "%-*s  %s\n", width, head[i], tail[i]
        else print lines[i]
      }
    }'
}

same_text() {
  cmp -s <(tr -d '[:space:]' <"$1") <(tr -d '[:space:]' <"$2")
}

# Replaces the file $1, or the one it links to, with the formatted output.
replace() {
  local target links
  target=$(realpath -- "$1")
  links=$(stat -c %h -- "$target")
  new=$(mktemp -- "$(dirname -- "$target")/.hledger-fmt.XXXXXX")
  cat "$tmp/out" >"$new"
  cp --attributes-only --preserve=mode,ownership -- "$target" "$new"
  if ! cmp -s "$tmp/src" "$target"; then
    fail "$1: changed while being formatted; left as it is"
    rm -f -- "$new"
    new=
    return
  elif ((links > 1)); then
    # Moving a new file into place would break the hard links.
    cat "$tmp/out" >"$target"
    rm -f -- "$new"
  else
    mv -f -- "$new" "$target"
  fi
  new=
  echo "hledger-fmt: formatted $1" >&2
}

changed=0
for f in "${files[@]}"; do
  if ! cat -- "$f" >"$tmp/src"; then
    fail "$f: could not be read"
    continue
  fi
  if [[ ! -s $tmp/src ]]; then
    : >"$tmp/out"
  elif ! collapse_amount_gaps <"$tmp/src" |
    "$HLEDGER_FMT" --no-diff --exit-zero-on-changes - |
    tr '\001' ' ' |
    align_account_comments >"$tmp/out"; then
    fail "$f: could not be formatted"
    continue
  elif ! same_text "$tmp/src" "$tmp/out"; then
    fail "$f: left as it is, since formatting would change its text (one cause is a one-character amount, such as 5)"
    continue
  fi

  same=1
  cmp -s "$tmp/src" "$tmp/out" || same=0
  ((same)) || changed=1

  if ((fix)) && [[ $f != - && -f $f ]]; then
    if ((! same)); then
      replace "$f"
    fi
  elif ((fix || ! show_diff)); then
    cat "$tmp/out"
  elif ((! same)); then
    diff -u --label "$f" --label "$f" "$tmp/src" "$tmp/out" || true
  fi
done

if ((failed)); then
  exit 1
elif ((changed && ! exit_zero)); then
  exit 2
fi
