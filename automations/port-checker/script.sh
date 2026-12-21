#!/usr/bin/env bash
# Check host:port pairs with a timeout and print an open/closed table.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: script.sh [--timeout SECONDS] [--file FILE] [HOST:PORT ...]

Tries a TCP connection to each target and prints HOST, PORT and STATUS
(open or closed). A target that does not answer in time counts as closed.

  --timeout SECONDS  seconds to wait for each target, 1 to 60 (default: 2)
  --file FILE        read targets from FILE, one per line; # starts a comment
  -h, --help         show this help

Exit codes: 0 every port is open, 1 at least one is closed, 2 wrong options.
USAGE
}

usage_error() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

# A target is HOST:PORT with a plain host name or IPv4 address and a port
# from 1 to 65535.
valid_target() {
  local host=${1%:*} port=${1##*:}
  [[ "$1" == *:* && "$host" =~ ^[A-Za-z0-9.-]+$ ]] || return 1
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && ((port <= 65535))
}

# Succeed when a TCP connection opens within the timeout. Bash opens the
# connection itself through /dev/tcp, so no nc or telnet is needed.
# Host and port go in as arguments, never pasted into the command string.
port_open() {
  local seconds=$1 host=$2 port=$3
  # shellcheck disable=SC2016  # the single quotes are on purpose: $1 and $2 belong to the inner bash
  timeout "$seconds" bash -c 'exec 3<>"/dev/tcp/$1/$2"' _ "$host" "$port" 2>/dev/null
}

# Print the targets in a file, one per line, without comments or spaces.
read_targets_file() {
  local file=$1 line
  # read without IFS= trims the spaces around each line.
  while read -r line || [[ -n "$line" ]]; do
    line=${line%$'\r'}   # a file saved on Windows ends lines with \r
    line=${line%%#*}     # drop comments
    if [[ -n "${line// /}" ]]; then
      echo "${line%% *}"
    fi
  done <"$file"
}

main() {
  local seconds=2 failed=0 target host port status
  local -a targets=()

  while (($# > 0)); do
    case "$1" in
      -h | --help)
        usage
        return 0
        ;;
      --timeout | --file)
        (($# >= 2)) || usage_error "$1 needs a value"
        if [[ "$1" == --timeout ]]; then
          seconds=$2
        else
          [[ -f "$2" ]] || usage_error "file not found: $2"
          mapfile -t -O "${#targets[@]}" targets < <(read_targets_file "$2")
        fi
        shift 2
        ;;
      -*) usage_error "unknown option: $1" ;;
      *)
        targets+=("$1")
        shift
        ;;
    esac
  done

  if ! [[ "$seconds" =~ ^[1-9][0-9]?$ ]] || ((seconds > 60)); then
    usage_error "--timeout must be a number from 1 to 60"
  fi
  ((${#targets[@]} > 0)) || usage_error "give at least one HOST:PORT"
  # Check every target first, so a typo fails before any connection is made.
  for target in "${targets[@]}"; do
    valid_target "$target" || usage_error "invalid target: '$target' (expected HOST:PORT)"
  done

  printf '%-30s %-6s %s\n' HOST PORT STATUS
  for target in "${targets[@]}"; do
    host=${target%:*}
    port=${target##*:}
    if port_open "$seconds" "$host" "$port"; then
      status=open
    else
      status=closed
      failed=1
    fi
    printf '%-30s %-6s %s\n' "$host" "$port" "$status"
  done
  return "$failed"
}

main "$@"
