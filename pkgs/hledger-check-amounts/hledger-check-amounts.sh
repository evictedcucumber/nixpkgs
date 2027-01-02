# Enforces amounts like `ZAR 1 234.56` or `USD 12.34` (currencies, two decimals) or `"STX40" 1 234.5678` (units, four decimals).
# Usage: hledger-check-amounts FILE...

number='-?(0|[1-9][0-9]{0,2}( [0-9]{3})*)'
currency_re="^(ZAR|USD) $number\.[0-9]{2}$"
units_re="^(\"[A-Z][A-Z0-9]*\"|[A-Z]+) +$number\.[0-9]{4}$"
example='ZAR 1 234.56, USD 12.34 or "STX40" 1 234.5678'
status=0

# Trims surrounding whitespace from the variable named $1, in place.
trim() {
  local -n ref=$1
  ref=${ref#"${ref%%[![:space:]]*}"}
  ref=${ref%"${ref##*[![:space:]]}"}
}

for file in "$@"; do
  if ! [[ -f $file && -r $file ]]; then
    printf '%s: cannot read file\n' "$file" >&2
    status=1
    continue
  fi
  lineno=0
  while IFS= read -r line || [[ -n $line ]]; do
    ((++lineno))
    # Postings are indented; skip everything else.
    [[ $line =~ ^[[:space:]] ]] || continue
    line=${line%%;*}
    trim line
    [[ -z $line || $line == \#* ]] && continue
    # Drop a cleared or pending status marker.
    if [[ $line == [*!]* ]]; then
      line=${line:1}
      trim line
    fi
    # The account ends at the first run of 2+ spaces or a tab.
    by_spaces=${line%%  *}
    by_tab=${line%%$'\t'*}
    account=$by_spaces
    ((${#by_tab} < ${#account})) && account=$by_tab
    [[ $account == "$line" ]] && continue
    rest=${line:${#account}}
    # Longer markers come first so `==*` is not split as `=`.
    for marker in '==*' '=*' '==' '=' '@@' '@'; do
      rest=${rest//"$marker"/$'\n'}
    done
    while IFS= read -r amount; do
      trim amount
      # Skip empty parts (balance assignment) and auto-posting multipliers.
      [[ -z $amount || $amount == \** ]] && continue
      if ! [[ $amount =~ $currency_re || ($amount != ZAR\ * && $amount != USD\ * && $amount =~ $units_re) ]]; then
        printf "%s:%d: bad amount '%s' (expected like '%s')\n" "$file" "$lineno" "$amount" "$example" >&2
        status=1
      fi
    done <<<"$rest"
  done <"$file"
done

exit $status
