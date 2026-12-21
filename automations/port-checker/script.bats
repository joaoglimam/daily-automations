#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/script.sh"
  # A fake "timeout" replaces the network: port 443 is open, port 9 hangs
  # (exit 124, like the real timeout), every other port is refused.
  # It also records its arguments, so the tests can check the timeout value.
  mkdir "$BATS_TEST_TMPDIR/bin"
  cat >"$BATS_TEST_TMPDIR/bin/timeout" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >>"$BATS_TEST_TMPDIR/timeout.log"
port=${!#}
case "$port" in
  443) exit 0 ;;
  9) exit 124 ;;
  *) exit 1 ;;
esac
FAKE
  chmod +x "$BATS_TEST_TMPDIR/bin/timeout"
}

# Run the script with the fake timeout first in PATH.
run_fake() {
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run bash "$SCRIPT" "$@"
}

@test "prints a table and exits 0 when every port is open" {
  run_fake web01.example.com:443 db01.example.com:443
  [ "$status" -eq 0 ]
  [[ "${lines[0]}" =~ ^HOST\ +PORT\ +STATUS$ ]]
  [[ "${lines[1]}" =~ ^web01\.example\.com\ +443\ +open$ ]]
  [[ "${lines[2]}" =~ ^db01\.example\.com\ +443\ +open$ ]]
}

@test "exits 1 when any port is closed and still checks the rest" {
  run_fake web01.example.com:22 web01.example.com:443
  [ "$status" -eq 1 ]
  [[ "${lines[1]}" =~ ^web01\.example\.com\ +22\ +closed$ ]]
  [[ "${lines[2]}" =~ ^web01\.example\.com\ +443\ +open$ ]]
}

@test "reports a port that times out as closed" {
  run_fake 192.0.2.10:9
  [ "$status" -eq 1 ]
  [[ "${lines[1]}" =~ ^192\.0\.2\.10\ +9\ +closed$ ]]
}

@test "uses a 2 second timeout by default and accepts --timeout" {
  run_fake web01.example.com:443
  [[ "$(cat "$BATS_TEST_TMPDIR/timeout.log")" == "2 "* ]]
  rm "$BATS_TEST_TMPDIR/timeout.log"
  run_fake --timeout 5 web01.example.com:443
  [[ "$(cat "$BATS_TEST_TMPDIR/timeout.log")" == "5 "* ]]
}

@test "reads targets from a file, skipping comments and blank lines" {
  printf '# test-only targets\n\nweb01.example.com:443\n  db01.example.com:5432  \n' >"$BATS_TEST_TMPDIR/targets.txt"
  run_fake --file "$BATS_TEST_TMPDIR/targets.txt"
  [ "$status" -eq 1 ]
  [ "${#lines[@]}" -eq 3 ]
  [[ "${lines[1]}" =~ ^web01\.example\.com\ +443\ +open$ ]]
  [[ "${lines[2]}" =~ ^db01\.example\.com\ +5432\ +closed$ ]]
}

@test "checks a real closed port on this machine" {
  # Port 1 (tcpmux) is closed on any normal machine and CI runner.
  run bash "$SCRIPT" --timeout 2 127.0.0.1:1
  [ "$status" -eq 1 ]
  [[ "${lines[1]}" =~ ^127\.0\.0\.1\ +1\ +closed$ ]]
}

@test "rejects invalid targets before checking anything" {
  local target
  for target in web01 web01: :443 web01:0 web01:65536 web01:http 'bad host:80'; do
    run_fake web01.example.com:443 "$target"
    [ "$status" -eq 2 ]
    [[ "$output" == *"invalid target"* ]]
  done
  [ ! -e "$BATS_TEST_TMPDIR/timeout.log" ]
}

@test "rejects an invalid --timeout" {
  local value
  for value in 0 61 abc 1.5 ""; do
    run_fake --timeout "$value" web01.example.com:443
    [ "$status" -eq 2 ]
  done
}

@test "rejects no targets, a missing file and unknown options" {
  run_fake
  [ "$status" -eq 2 ]
  run_fake --file "$BATS_TEST_TMPDIR/missing.txt"
  [ "$status" -eq 2 ]
  run_fake --nope
  [ "$status" -eq 2 ]
}

@test "prints the usage with --help" {
  run bash "$SCRIPT" --help
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage:"* ]]
}
