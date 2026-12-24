#!/usr/bin/env bats

# run --separate-stderr needs bats 1.5.
bats_require_minimum_version 1.5.0

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/script.sh"
  # Every test gets its own TMPDIR, so it can check that nothing is left behind.
  export TMPDIR="$BATS_TEST_TMPDIR/tmp"
  mkdir -p "$TMPDIR"
  # Fake input files, test-only values. The space checks the quoting.
  printf 'web01\nweb02\ndb01\n' >"$BATS_TEST_TMPDIR/hosts.txt"
  printf 'one line\n' >"$BATS_TEST_TMPDIR/my notes.txt"
}

temp_is_empty() {
  [ -z "$(ls -A "$TMPDIR")" ]
}

@test "prints a tab-separated line count per file on stdout" {
  run --separate-stderr bash "$SCRIPT" "$BATS_TEST_TMPDIR/hosts.txt" "$BATS_TEST_TMPDIR/my notes.txt"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "3	$BATS_TEST_TMPDIR/hosts.txt" ]
  [ "${lines[1]}" = "1	$BATS_TEST_TMPDIR/my notes.txt" ]
  temp_is_empty
}

@test "logs with a UTC timestamp and level on stderr only" {
  run --separate-stderr bash "$SCRIPT" "$BATS_TEST_TMPDIR/hosts.txt"
  [ "$status" -eq 0 ]
  [[ "$stderr" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\ \[INFO\]\ script.sh:\ counting\ lines\ in\ 1\ file ]]
  [[ "$output" != *"[INFO]"* ]]
}

@test "shows DEBUG lines only with -v" {
  run --separate-stderr bash "$SCRIPT" "$BATS_TEST_TMPDIR/hosts.txt"
  [[ "$stderr" != *"[DEBUG]"* ]]
  run --separate-stderr bash "$SCRIPT" -v "$BATS_TEST_TMPDIR/hosts.txt"
  [ "$status" -eq 0 ]
  [[ "$stderr" == *"[DEBUG]"*"work folder"* ]]
}

@test "writes the report to a file with -o" {
  run bash "$SCRIPT" -o "$BATS_TEST_TMPDIR/report.tsv" "$BATS_TEST_TMPDIR/hosts.txt"
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/report.tsv")" = "3	$BATS_TEST_TMPDIR/hosts.txt" ]
  temp_is_empty
}

@test "changes nothing with -n" {
  run --separate-stderr bash "$SCRIPT" -n -o "$BATS_TEST_TMPDIR/report.tsv" "$BATS_TEST_TMPDIR/hosts.txt"
  [ "$status" -eq 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/report.tsv" ]
  [[ "$stderr" == *"dry run: would write 1 line(s) to $BATS_TEST_TMPDIR/report.tsv"* ]]
  temp_is_empty
}

@test "reports the failing line and still cleans up after an error" {
  run --separate-stderr bash "$SCRIPT" -o "$BATS_TEST_TMPDIR/missing/report.tsv" "$BATS_TEST_TMPDIR/hosts.txt"
  [ "$status" -eq 1 ]
  [[ "$stderr" =~ \[ERROR\]\ script.sh:\ line\ [0-9]+:\ \'mv\ .*\'\ failed\ with\ exit\ code\ 1 ]]
  temp_is_empty
}

@test "cleans up and exits with 143 when terminated" {
  mkfifo "$BATS_TEST_TMPDIR/slow"
  # 3>&-: bats reserves file descriptor 3, and a background job must not keep it open.
  bash "$SCRIPT" "$BATS_TEST_TMPDIR/slow" 2>"$BATS_TEST_TMPDIR/stderr" 3>&- &
  local pid=$! fd
  # Wait until the script has created its work folder and blocks on the pipe.
  for _ in $(seq 50); do
    [ -n "$(ls -A "$TMPDIR")" ] && break
    sleep 0.1
  done
  kill -TERM "$pid"
  # Bash runs the trap when the current command ends: open and close the pipe until
  # the reader sees end of file. Read-write opens never block, even with no reader yet.
  for _ in $(seq 50); do
    kill -0 "$pid" 2>/dev/null || break
    exec {fd}<>"$BATS_TEST_TMPDIR/slow"
    exec {fd}>&-
    sleep 0.1
  done
  local status=0
  wait "$pid" || status=$?
  [ "$status" -eq 143 ]
  grep -q '\[WARN\] script.sh: terminated' "$BATS_TEST_TMPDIR/stderr"
  temp_is_empty
}

@test "rejects unknown options, a missing value and unreadable files with exit code 2" {
  run bash "$SCRIPT" -x "$BATS_TEST_TMPDIR/hosts.txt"
  [ "$status" -eq 2 ]
  [[ "$output" == *"unknown option: -x"* ]]
  run bash "$SCRIPT" "$BATS_TEST_TMPDIR/hosts.txt" -o
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" -o
  [ "$status" -eq 2 ]
  [[ "$output" == *"-o needs a value"* ]]
  run bash "$SCRIPT" "$BATS_TEST_TMPDIR/missing.txt"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT"
  [ "$status" -eq 2 ]
  temp_is_empty
}

@test "prints the usage with -h" {
  run bash "$SCRIPT" -h
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage:"* ]]
}
