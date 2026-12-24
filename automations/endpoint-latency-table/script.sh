#!/usr/bin/env bash
# Request a list of endpoints with curl and print the status code and latency of each.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: script.sh [-t SECONDS] [-f FILE] [URL...]

Requests each URL once (GET, redirects not followed) and prints its HTTP status
and total time in milliseconds.

  -t SECONDS  timeout per request, 1 to 300 (default: 5)
  -f FILE     read URLs from FILE, one per line (# comments and blank lines are skipped)
  -h          show this help

Exit codes: 0 every endpoint answered 2xx or 3xx, 1 at least one did not, 2 wrong usage.
USAGE
}

usage_error() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

# The curl exit codes people meet most, in words.
curl_reason() {
  case "$1" in
    6) echo "host name not found" ;;
    7) echo "connection refused or host down" ;;
    28) echo "timed out after $2 s" ;;
    35 | 60) echo "TLS error" ;;
    *) echo "curl exit code $1" ;;
  esac
}

# Print one table row for URL. Returns 1 when the endpoint is not healthy.
check_endpoint() {
  local url=$1 timeout=$2 result rc=0 code seconds ms

  # -w prints the status and the time after the body, which -o throws away.
  result=$(curl -sS -o /dev/null --max-time "$timeout" -w '%{http_code} %{time_total}' -- "$url" 2>/dev/null) || rc=$?
  if ((rc != 0)); then
    printf '%-6s  %5s     %s  (%s)\n' "ERR" "-" "$url" "$(curl_reason "$rc" "$timeout")"
    return 1
  fi

  read -r code seconds <<<"$result"
  # awk does the decimal maths: Bash only has integers.
  ms=$(awk -v s="$seconds" 'BEGIN { printf "%d", s * 1000 + 0.5 }')
  printf '%-6s  %5s ms  %s\n' "$code" "$ms" "$url"
  [[ "$code" == [23]?? ]]
}

main() {
  local opt timeout=5 file="" url failed=0
  local -a urls=()

  while getopts ':ht:f:' opt; do
    case "$opt" in
      h)
        usage
        return 0
        ;;
      t) timeout=$OPTARG ;;
      f) file=$OPTARG ;;
      :) usage_error "-$OPTARG needs a value" ;;
      *) usage_error "unknown option: -$OPTARG" ;;
    esac
  done
  shift $((OPTIND - 1))

  if [[ ! "$timeout" =~ ^[0-9]+$ ]] || ((10#$timeout < 1 || 10#$timeout > 300)); then
    usage_error "-t must be a whole number from 1 to 300"
  fi
  if [[ -n "$file" ]]; then
    [[ -r "$file" ]] || usage_error "cannot read file: $file"
    while IFS= read -r url || [[ -n "$url" ]]; do
      url=${url%$'\r'}
      [[ -z "${url// /}" || "$url" == \#* ]] || urls+=("$url")
    done <"$file"
  fi
  urls+=("$@")
  ((${#urls[@]} > 0)) || usage_error "give at least one URL"

  # Check every URL before the first request, so a typo does not stop the run halfway.
  for url in "${urls[@]}"; do
    [[ "$url" =~ ^https?://[^[:space:]]+$ ]] || usage_error "not an http(s) URL: $url"
  done
  command -v curl >/dev/null || usage_error "curl is required"

  printf '%-6s  %8s  %s\n' "STATUS" "LATENCY" "URL"
  for url in "${urls[@]}"; do
    check_endpoint "$url" "$((10#$timeout))" || failed=$((failed + 1))
  done

  if ((failed > 0)); then
    echo "$failed of ${#urls[@]} endpoints failed"
    return 1
  fi
}

main "$@"
