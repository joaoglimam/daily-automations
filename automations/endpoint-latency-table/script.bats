#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/script.sh"
  # A fake curl first on the PATH: it answers by URL and records its arguments.
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat >"$BATS_TEST_TMPDIR/bin/curl" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$BATS_TEST_TMPDIR/curl-calls"
url=${*: -1}
case "$url" in
  *slow*) exit 28 ;;
  *refused*) exit 7 ;;
  *nodns*) exit 6 ;;
  *error*) printf '500 0.250400' ;;
  *moved*) printf '301 0.040000' ;;
  *) printf '200 0.123456' ;;
esac
FAKE
  chmod +x "$BATS_TEST_TMPDIR/bin/curl"
  FAKE_PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

@test "prints status and latency in milliseconds for each endpoint" {
  PATH="$FAKE_PATH" run bash "$SCRIPT" https://api.example.com/health https://www.example.com/moved
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "STATUS   LATENCY  URL" ]
  [ "${lines[1]}" = "200       123 ms  https://api.example.com/health" ]
  [ "${lines[2]}" = "301        40 ms  https://www.example.com/moved" ]
}

@test "returns 1 when an endpoint answers with an error status" {
  PATH="$FAKE_PATH" run bash "$SCRIPT" https://api.example.com/health https://api.example.com/error
  [ "$status" -eq 1 ]
  [ "${lines[2]}" = "500       250 ms  https://api.example.com/error" ]
  [ "${lines[3]}" = "1 of 2 endpoints failed" ]
}

@test "explains curl failures instead of showing a status" {
  PATH="$FAKE_PATH" run bash "$SCRIPT" https://slow.example.com https://refused.example.com https://nodns.example.com
  [ "$status" -eq 1 ]
  [ "${lines[1]}" = "ERR         -     https://slow.example.com  (timed out after 5 s)" ]
  [ "${lines[2]}" = "ERR         -     https://refused.example.com  (connection refused or host down)" ]
  [ "${lines[3]}" = "ERR         -     https://nodns.example.com  (host name not found)" ]
}

@test "passes the timeout to curl and reads URLs from a file" {
  printf '# comment\nhttps://api.example.com/a\n\nhttps://api.example.com/b\n' >"$BATS_TEST_TMPDIR/urls.txt"
  PATH="$FAKE_PATH" run bash "$SCRIPT" -t 2 -f "$BATS_TEST_TMPDIR/urls.txt"
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 3 ]
  grep -q -- '--max-time 2 .*https://api.example.com/a' "$BATS_TEST_TMPDIR/curl-calls"
}

@test "measures a real local HTTP server" {
  command -v python3 >/dev/null || skip "python3 is not installed"
  mkdir "$BATS_TEST_TMPDIR/site" && echo ok >"$BATS_TEST_TMPDIR/site/index.html"
  local port=$((20000 + RANDOM % 20000))
  python3 -m http.server "$port" --bind 127.0.0.1 --directory "$BATS_TEST_TMPDIR/site" >/dev/null 2>&1 3>&- &
  local server=$!
  for _ in $(seq 50); do
    curl -s -o /dev/null "http://127.0.0.1:$port/" && break
    sleep 0.1
  done
  run bash "$SCRIPT" "http://127.0.0.1:$port/" "http://127.0.0.1:$port/missing"
  kill "$server"
  [ "$status" -eq 1 ]
  [[ "${lines[1]}" =~ ^200\ +[0-9]+\ ms\ \ http://127.0.0.1:$port/$ ]]
  [[ "${lines[2]}" =~ ^404\  ]]
}

@test "rejects bad URLs, a bad timeout, a missing file and no URLs with exit code 2" {
  run bash "$SCRIPT" ftp://files.example.com
  [ "$status" -eq 2 ]
  [[ "$output" == *"not an http(s) URL"* ]]
  run bash "$SCRIPT" -t 0 https://api.example.com
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" -f "$BATS_TEST_TMPDIR/missing.txt"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" -x
  [ "$status" -eq 2 ]
}

@test "prints the usage with -h" {
  run bash "$SCRIPT" -h
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage:"* ]]
}
