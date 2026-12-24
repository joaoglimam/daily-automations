#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/script.sh"
  # A fake crontab first on the PATH: it keeps the table in a file and counts installs.
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat >"$BATS_TEST_TMPDIR/bin/crontab" <<'FAKE'
#!/usr/bin/env bash
store="$BATS_TEST_TMPDIR/crontab.txt"
if [[ "$1" == "-l" ]]; then
  [[ -f "$store" ]] || { echo "no crontab for tester" >&2; exit 1; }
  cat "$store"
else
  cat "$1" >"$store"
  echo install >>"$BATS_TEST_TMPDIR/installs"
fi
FAKE
  chmod +x "$BATS_TEST_TMPDIR/bin/crontab"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  TABLE="$BATS_TEST_TMPDIR/crontab.txt"
}

installs() {
  if [[ -f "$BATS_TEST_TMPDIR/installs" ]]; then wc -l <"$BATS_TEST_TMPDIR/installs" | tr -d ' '; else echo 0; fi
}

@test "adds an entry to an empty crontab" {
  run bash "$SCRIPT" -i backup -s "30 2 * * *" -c "/usr/local/bin/backup.sh --quiet"
  [ "$status" -eq 0 ]
  [ "$output" = "added: backup" ]
  [ "$(cat "$TABLE")" = "30 2 * * * /usr/local/bin/backup.sh --quiet # managed:backup" ]
}

@test "keeps the lines it does not manage" {
  printf 'MAILTO=ops@example.com\n0 * * * * /opt/other.sh\n' >"$TABLE"
  run bash "$SCRIPT" -i backup -s "30 2 * * *" -c "/usr/local/bin/backup.sh"
  [ "$status" -eq 0 ]
  [ "$(sed -n 1p "$TABLE")" = "MAILTO=ops@example.com" ]
  [ "$(sed -n 2p "$TABLE")" = "0 * * * * /opt/other.sh" ]
  [ "$(sed -n 3p "$TABLE")" = "30 2 * * * /usr/local/bin/backup.sh # managed:backup" ]
}

@test "a second run changes nothing" {
  bash "$SCRIPT" -i backup -s "30 2 * * *" -c "/usr/local/bin/backup.sh"
  run bash "$SCRIPT" -i backup -s "30 2 * * *" -c "/usr/local/bin/backup.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "unchanged: backup" ]
  [ "$(installs)" -eq 1 ]
}

@test "updates the entry in place without a duplicate" {
  printf '0 * * * * /opt/first.sh\n30 2 * * * /usr/local/bin/backup.sh # managed:backup\n0 5 * * * /opt/last.sh\n' >"$TABLE"
  run bash "$SCRIPT" -i backup -s "15 3 * * *" -c "/usr/local/bin/backup.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "updated: backup" ]
  [ "$(sed -n 2p "$TABLE")" = "15 3 * * * /usr/local/bin/backup.sh # managed:backup" ]
  [ "$(grep -c 'managed:backup' "$TABLE")" -eq 1 ]
  [ "$(wc -l <"$TABLE" | tr -d ' ')" -eq 3 ]
}

@test "does not confuse an id with a longer one that starts the same" {
  printf '0 1 * * * /opt/backup2.sh # managed:backup2\n' >"$TABLE"
  run bash "$SCRIPT" -i backup -s "30 2 * * *" -c "/usr/local/bin/backup.sh"
  [ "$output" = "added: backup" ]
  [ "$(grep -c 'managed:backup2$' "$TABLE")" -eq 1 ]
}

@test "removes an entry, and reports an entry that is already absent" {
  printf '0 * * * * /opt/other.sh\n30 2 * * * /usr/local/bin/backup.sh # managed:backup\n' >"$TABLE"
  run bash "$SCRIPT" -i backup -r
  [ "$status" -eq 0 ]
  [ "$output" = "removed: backup" ]
  [ "$(cat "$TABLE")" = "0 * * * * /opt/other.sh" ]

  run bash "$SCRIPT" -i backup -r
  [ "$output" = "absent: backup" ]
  [ "$(installs)" -eq 1 ]
}

@test "shows the new crontab with -n and installs nothing" {
  run bash "$SCRIPT" -n -i report -s "@daily" -c "/opt/report.sh"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "would be added: report" ]
  [ "${lines[1]}" = "@daily /opt/report.sh # managed:report" ]
  [ ! -f "$TABLE" ]
}

@test "lists the managed entries with -l" {
  printf 'MAILTO=ops@example.com\n@reboot /opt/start.sh # managed:start\n30 2 * * * /opt/backup.sh # managed:backup\n' >"$TABLE"
  run bash "$SCRIPT" -l
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "start   @reboot /opt/start.sh" ]
  [ "${lines[1]}" = "backup  30 2 * * * /opt/backup.sh" ]
}

@test "rejects bad schedules, ids and missing values with exit code 2" {
  local schedule
  for schedule in "* * * *" "61x * * * *" "@sometimes" "* * * * * *"; do
    run bash "$SCRIPT" -i backup -s "$schedule" -c "/opt/backup.sh"
    [ "$status" -eq 2 ]
  done
  run bash "$SCRIPT" -i "Bad Id" -s "* * * * *" -c "/opt/x.sh"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" -i backup -s "* * * * *"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" -s "* * * * *" -c "/opt/x.sh"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" -i backup -r -s "* * * * *" -c "/opt/x.sh"
  [ "$status" -eq 2 ]
  [ ! -f "$TABLE" ]
}

@test "prints the usage with -h" {
  run bash "$SCRIPT" -h
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage:"* ]]
}
