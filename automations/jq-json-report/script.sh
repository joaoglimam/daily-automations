#!/usr/bin/env bash
# Turn a JSON array of objects into a readable table using jq.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: script.sh [--fields A,B,...] [--sort FIELD | --count-by FIELD] [FILE]

Reads a JSON array of objects from FILE (or standard input) and prints it
as an aligned table. Missing and null values show as "-"; lists and objects
show as compact JSON.

  --fields A,B,...  columns to show, in this order (default: keys of the first item)
  --sort FIELD      sort the rows by FIELD
  --count-by FIELD  print how many items have each value of FIELD instead
  -h, --help        show this help

Exit codes: 0 success, 2 wrong options or input that is not an array of objects.
USAGE
}

usage_error() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

# jq helper shared by both reports: one table cell as text.
readonly JQ_CELL='def cell: if . == null then "-" elif type == "string" then . else tojson end;'

# Print one TSV line per row (header first) for the chosen fields.
rows_tsv() {
  jq -r --arg fields "$1" --arg sort "$2" "$JQ_CELL"'
    (if $fields == "" then (.[0] | keys_unsorted) else ($fields | split(",")) end) as $cols
    | (if $sort == "" then . else sort_by(.[$sort]) end) as $rows
    | ($cols | map(ascii_upcase)), ($rows[] | [.[$cols[]] | cell])
    | @tsv'
}

# Print a VALUE / COUNT table, most common value first.
counts_tsv() {
  jq -r --arg field "$1" "$JQ_CELL"'
    [group_by(.[$field] | cell)[] | [(.[0][$field] | cell), length]]
    | sort_by(-.[1])
    | ([$field | ascii_upcase, "COUNT"]), .[]
    | @tsv'
}

# Pad every column to its widest cell, two spaces apart. awk keeps the whole
# table in memory, because the widths are only known after the last line.
align() {
  awk -F'\t' '
    {
      for (i = 1; i <= NF; i++) {
        cell[NR, i] = $i
        if (length($i) > width[i]) width[i] = length($i)
      }
      if (NF > cols) cols = NF
    }
    END {
      for (r = 1; r <= NR; r++) {
        line = ""
        for (i = 1; i < cols; i++) line = line sprintf("%-" width[i] "s  ", cell[r, i])
        print line cell[r, cols]
      }
    }'
}

main() {
  local fields="" sort="" count_by="" file="" json

  while (($# > 0)); do
    case "$1" in
      -h | --help)
        usage
        return 0
        ;;
      --fields | --sort | --count-by)
        (($# >= 2)) && [[ -n "$2" ]] || usage_error "$1 needs a value"
        case "$1" in
          --fields) fields=$2 ;;
          --sort) sort=$2 ;;
          --count-by) count_by=$2 ;;
        esac
        shift 2
        ;;
      -*) usage_error "unknown option: $1" ;;
      *)
        [[ -z "$file" ]] || usage_error "give only one file"
        file=$1
        shift
        ;;
    esac
  done

  if [[ -n "$count_by" && (-n "$sort" || -n "$fields") ]]; then
    usage_error "--count-by cannot be used with --sort or --fields"
  fi
  # Only builtins here: without jq on the PATH, other tools such as cat may be missing too.
  if ! command -v jq >/dev/null; then
    echo "error: jq is required (https://jqlang.org)" >&2
    exit 2
  fi
  if [[ -n "$file" && ! -f "$file" ]]; then
    usage_error "file not found: $file"
  fi

  # Read the input once, so it can be checked and then formatted.
  json=$(<"${file:-/dev/stdin}")
  if ! jq -e 'type == "array" and all(.[]; type == "object")' <<<"$json" >/dev/null 2>&1; then
    echo "error: the input must be a JSON array of objects" >&2
    exit 2
  fi
  if [[ "$(jq length <<<"$json")" -eq 0 ]]; then
    echo "no items"
    return 0
  fi

  if [[ -n "$count_by" ]]; then
    counts_tsv "$count_by" <<<"$json" | align
  else
    rows_tsv "$fields" "$sort" <<<"$json" | align
  fi
}

main "$@"
