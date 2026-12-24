#!/usr/bin/env bash
# Audit an sshd_config file against a hardening baseline and print PASS or FAIL per rule.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: script.sh [-q] [FILE]

Checks FILE (default: /etc/ssh/sshd_config) the way sshd reads it: keywords in
any case, the first value wins, Include files are read where they appear, and
settings inside Match blocks do not count. Options that are not set get the
sshd default and are marked "(default)".

  -q  quiet: show only the failed rules
  -h  show this help

Exit codes: 0 every rule passed, 1 at least one failed, 2 wrong usage.
For the effective settings of a running server, sshd -T (as root) is the source of truth.
USAGE
}

usage_error() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

# Keyword | check | expected | sshd default when the keyword is not set.
readonly RULES=(
  "PermitRootLogin|eq|no|prohibit-password"
  "PasswordAuthentication|eq|no|yes"
  "PermitEmptyPasswords|eq|no|no"
  "KbdInteractiveAuthentication|eq|no|yes"
  "PubkeyAuthentication|eq|yes|yes"
  "X11Forwarding|eq|no|no"
  "MaxAuthTries|le|4|6"
  "LoginGraceTime|le|60|120"
)

# Print the config with each Include line replaced by the files it names, in place.
expand_includes() {
  local file=$1 base=$2 depth=$3 line pattern included
  local -a patterns
  ((depth < 8)) || { echo "error: Include nested too deep in $file" >&2; exit 2; }
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ ^[[:space:]]*[Ii][Nn][Cc][Ll][Uu][Dd][Ee]([[:space:]]+|[[:space:]]*=[[:space:]]*)(.+)$ ]]; then
      read -r -a patterns <<<"${BASH_REMATCH[2]}"
      for pattern in "${patterns[@]}"; do
        # Relative paths start at the folder of the main file, like /etc/ssh for sshd.
        [[ "$pattern" == /* ]] || pattern="$base/$pattern"
        # compgen -G expands the glob safely; sort gives the same order as sshd.
        while IFS= read -r included; do
          expand_includes "$included" "$base" $((depth + 1))
        done < <(compgen -G "$pattern" | sort)
      done
    else
      printf '%s\n' "$line"
    fi
  done <"$file"
}

# Print "keyword<TAB>value" (both lowercase) for the first setting of each keyword,
# stopping at the first Match block.
first_values() {
  awk '
    { sub(/\r$/, ""); line = $0; sub(/^[ \t]+/, "", line) }
    line == "" || line ~ /^#/ { next }
    match(line, /^[A-Za-z0-9]+/) {
      key = tolower(substr(line, 1, RLENGTH))
      rest = substr(line, RLENGTH + 1)
      sub(/^[ \t]*=?[ \t]*/, "", rest)
      split(rest, words, /[ \t]+/)
      if (key == "match") exit
      if (key == "challengeresponseauthentication") key = "kbdinteractiveauthentication"
      if (!(key in seen)) { seen[key] = 1; print key "\t" tolower(words[1]) }
    }'
}

# LoginGraceTime accepts units: 90, 90s, 2m, 1h. Prints seconds, or nothing if invalid.
to_seconds() {
  local value=$1
  [[ "$value" =~ ^([0-9]+)([smhdw]?)$ ]] || return 0
  local number=${BASH_REMATCH[1]}
  case "${BASH_REMATCH[2]}" in
    m) echo $((10#$number * 60)) ;;
    h) echo $((10#$number * 3600)) ;;
    d) echo $((10#$number * 86400)) ;;
    w) echo $((10#$number * 604800)) ;;
    *) echo $((10#$number)) ;;
  esac
}

passes() {
  local check=$1 expected=$2 actual=$3 number
  if [[ "$check" == eq ]]; then
    [[ "$actual" == "$expected" ]]
    return
  fi
  number=$(to_seconds "$actual")
  # 0 means "no limit" for both MaxAuthTries and LoginGraceTime, so it fails.
  [[ -n "$number" ]] && ((number > 0 && number <= expected))
}

main() {
  local opt quiet=0 file key value rule name check expected default actual shown result
  local passed=0 failed=0
  local -A values=()

  while getopts ':hq' opt; do
    case "$opt" in
      h)
        usage
        return 0
        ;;
      q) quiet=1 ;;
      *) usage_error "unknown option: -$OPTARG" ;;
    esac
  done
  shift $((OPTIND - 1))
  file=${1:-/etc/ssh/sshd_config}
  [[ -f "$file" && -r "$file" ]] || usage_error "cannot read $file"

  while IFS=$'\t' read -r key value; do
    values[$key]=$value
  done < <(expand_includes "$file" "$(dirname "$file")" 0 | first_values)

  printf '%-6s  %-28s  %-8s  %s\n' RESULT RULE EXPECTED ACTUAL
  for rule in "${RULES[@]}"; do
    IFS='|' read -r name check expected default <<<"$rule"
    key=${name,,}
    actual=${values[$key]:-$default}
    shown=$actual
    [[ -n "${values[$key]:-}" ]] || shown="$actual (default)"

    if passes "$check" "$expected" "$actual"; then
      result=PASS
      passed=$((passed + 1))
    else
      result=FAIL
      failed=$((failed + 1))
    fi
    if [[ "$result" == FAIL || "$quiet" -eq 0 ]]; then
      printf '%-6s  %-28s  %-8s  %s\n' "$result" "$name" "$([[ "$check" == le ]] && echo "<= $expected" || echo "$expected")" "$shown"
    fi
  done

  echo "$passed passed, $failed failed"
  ((failed == 0))
}

main "$@"
