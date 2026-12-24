#!/usr/bin/env bash
# Template for production scripts: usage, getopts, logging, traps and cleanup.
# The example job counts the lines of each input file and writes a report.
# Copy the file, keep the frame and replace count_lines() with the real work.
set -Eeuo pipefail

readonly SCRIPT_NAME=${0##*/}

# Read by the traps, so they live outside main().
VERBOSE=0
WORK_DIR=""

usage() {
  cat <<USAGE
Usage: $SCRIPT_NAME [-h] [-v] [-n] [-o FILE] FILE...

Counts the lines of each FILE and prints "<lines><TAB><file>" per file.

  -o FILE  write the report to FILE instead of standard output
  -n       dry run: build the report, but do not write FILE
  -v       verbose: also log DEBUG lines
  -h       show this help

Logs go to standard error. Exit codes: 0 success, 1 failure, 2 wrong usage,
130 interrupted (Ctrl+C), 143 terminated.
USAGE
}

# log LEVEL MESSAGE: one line on stderr, so stdout only carries the real output.
log() {
  local level=$1
  shift
  if [[ "$level" == DEBUG && "$VERBOSE" -eq 0 ]]; then
    return 0
  fi
  printf '%s [%s] %s: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$level" "$SCRIPT_NAME" "$*" >&2
}

usage_error() {
  log ERROR "$1"
  usage >&2
  exit 2
}

# Runs on every exit: success, error, exit 2, or after a signal.
cleanup() {
  local status=$?
  if [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]]; then
    rm -rf -- "$WORK_DIR"
    log DEBUG "removed work folder $WORK_DIR"
  fi
  exit "$status"
}

# set -E passes this trap to functions and subshells too.
on_error() {
  log ERROR "line $2: '$3' failed with exit code $1"
}

trap cleanup EXIT
trap 'on_error "$?" "$LINENO" "$BASH_COMMAND"' ERR
trap 'log WARN "interrupted"; exit 130' INT
trap 'log WARN "terminated"; exit 143' TERM

# The example job. A plain assignment keeps the exit code of wc, so set -e
# stops the script if it fails; printf "$(wc ...)" would hide that failure.
count_lines() {
  local file lines
  for file in "$@"; do
    lines=$(wc -l <"$file")
    printf '%s\t%s\n' "${lines//[[:space:]]/}" "$file"
  done
}

main() {
  local opt file output="" dry_run=0 report count

  while getopts ':hvno:' opt; do
    case "$opt" in
      h)
        usage
        exit 0
        ;;
      v) VERBOSE=1 ;;
      n) dry_run=1 ;;
      o) output=$OPTARG ;;
      :) usage_error "-$OPTARG needs a value" ;;
      *) usage_error "unknown option: -$OPTARG" ;;
    esac
  done
  shift $((OPTIND - 1))

  (($# > 0)) || usage_error "give at least one file"
  for file in "$@"; do
    if [[ ! -r "$file" || -d "$file" ]]; then
      usage_error "cannot read file: $file"
    fi
  done

  # Private work folder; cleanup() removes it whatever happens next.
  WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/$SCRIPT_NAME.XXXXXX")
  log DEBUG "work folder $WORK_DIR"
  log INFO "counting lines in $# file(s)"

  report="$WORK_DIR/report.tsv"
  count_lines "$@" >"$report"

  if [[ -z "$output" ]]; then
    cat -- "$report"
  elif ((dry_run)); then
    count=$(wc -l <"$report")
    log INFO "dry run: would write ${count//[[:space:]]/} line(s) to $output"
  else
    # mv inside one file system is atomic: readers see the old report or the new one.
    mv -- "$report" "$output"
    log INFO "wrote $output"
  fi
}

main "$@"
