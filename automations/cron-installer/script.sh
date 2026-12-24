#!/usr/bin/env bash
# Add, update or remove a cron entry by id, without duplicates.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: script.sh -i ID -s "SCHEDULE" -c "COMMAND" [-n]
       script.sh -i ID -r [-n]
       script.sh -l

Keeps one crontab line per ID for the current user. The line ends with
"# managed:ID", so later runs find it again: the same values change nothing,
new values replace the line in place.

  -i ID        lowercase letters, digits, - and _
  -s SCHEDULE  five cron fields ("30 2 * * *") or @reboot, @hourly, @daily,
               @weekly, @monthly, @yearly
  -c COMMAND   the command to run
  -r           remove the entry
  -n           dry run: print the result and the new crontab, install nothing
  -l           list the managed entries
  -h           show this help

Exit codes: 0 success, 1 crontab failed, 2 wrong usage.
USAGE
}

usage_error() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

valid_schedule() {
  local schedule=$1 field
  local -a fields
  case "$schedule" in
    @reboot | @hourly | @daily | @midnight | @weekly | @monthly | @yearly | @annually) return 0 ;;
    @*) return 1 ;;
  esac
  read -r -a fields <<<"$schedule"
  ((${#fields[@]} == 5)) || return 1
  for field in "${fields[@]}"; do
    # Digits, * / , - and three-letter names (MON, JAN). Cron checks the ranges itself.
    [[ "$field" =~ ^([0-9*/,-]|[A-Za-z]{3})+$ ]] || return 1
  done
}

# The current table, or nothing when the user has no crontab yet.
read_crontab() {
  crontab -l 2>/dev/null || true
}

# The awk test for "this line ends with the marker". A plain grep would also
# match "# managed:backup2" when looking for "# managed:backup".
readonly AWK_MANAGED='function managed(line) {
  return length(line) >= length(marker) && substr(line, length(line) - length(marker) + 1) == marker
}'

# Read by the EXIT trap, so it lives outside main().
TMP_FILE=""
trap 'rm -f -- "$TMP_FILE"' EXIT

# Print the first line that carries MARKER.
find_entry() {
  awk -v marker="$1" "$AWK_MANAGED"'
    managed($0) { print; exit }'
}

# Print the table with the line for MARKER replaced by NEW_LINE (or appended
# when missing, or dropped when NEW_LINE is empty). Later copies are dropped too.
rewrite() {
  local marker=$1 new_line=$2
  awk -v marker="$marker" -v new_line="$new_line" "$AWK_MANAGED"'
    managed($0) { if (!done && new_line != "") print new_line; done = 1; next }
    { print }
    END { if (!done && new_line != "") print new_line }'
}

list_entries() {
  read_crontab | awk '
    match($0, / # managed:[a-z0-9_-]+$/) {
      ids[++n] = substr($0, RSTART + 11); lines[n] = substr($0, 1, RSTART - 1)
      if (length(ids[n]) > width) width = length(ids[n])
    }
    END { for (i = 1; i <= n; i++) printf "%-" width "s  %s\n", ids[i], lines[i] }'
}

main() {
  local opt id="" schedule="" command="" remove=0 dry_run=0 list=0
  local marker line current existing new result

  while getopts ':hi:s:c:rnl' opt; do
    case "$opt" in
      h)
        usage
        return 0
        ;;
      i) id=$OPTARG ;;
      s) schedule=$OPTARG ;;
      c) command=$OPTARG ;;
      r) remove=1 ;;
      n) dry_run=1 ;;
      l) list=1 ;;
      :) usage_error "-$OPTARG needs a value" ;;
      *) usage_error "unknown option: -$OPTARG" ;;
    esac
  done
  shift $((OPTIND - 1))
  (($# == 0)) || usage_error "unexpected argument: $1"
  command -v crontab >/dev/null || usage_error "crontab is not installed"

  if ((list)); then
    list_entries
    return 0
  fi

  [[ "$id" =~ ^[a-z0-9][a-z0-9_-]*$ ]] || usage_error "-i needs an id of lowercase letters, digits, - and _"
  if ((remove)); then
    [[ -z "$schedule$command" ]] || usage_error "-r cannot be used with -s or -c"
  else
    valid_schedule "$schedule" || usage_error "not a cron schedule: '$schedule'"
    [[ -n "$command" && "$command" != *$'\n'* ]] || usage_error "-c needs a one-line command"
  fi

  marker="# managed:$id"
  line=""
  ((remove)) || line="$schedule $command $marker"

  current=$(read_crontab)
  existing=$(printf '%s\n' "$current" | find_entry "$marker")
  if ((remove)); then
    result=$([[ -n "$existing" ]] && echo removed || echo absent)
  elif [[ -z "$existing" ]]; then
    result=added
  elif [[ "$existing" == "$line" ]]; then
    result=unchanged
  else
    result=updated
  fi

  if [[ "$result" == unchanged || "$result" == absent ]]; then
    echo "$result: $id"
    return 0
  fi

  if [[ -z "$current" ]]; then
    new=$line
  else
    new=$(printf '%s\n' "$current" | rewrite "$marker" "$line")
  fi

  if ((dry_run)); then
    echo "would be $result: $id"
    printf '%s\n' "$new"
    return 0
  fi

  # crontab FILE replaces the whole table in one step, so write the full new table first.
  TMP_FILE=$(mktemp)
  if [[ -n "$new" ]]; then
    printf '%s\n' "$new" >"$TMP_FILE"
  fi
  if ! crontab "$TMP_FILE"; then
    echo "error: crontab could not install the new table" >&2
    return 1
  fi
  echo "$result: $id"
}

main "$@"
