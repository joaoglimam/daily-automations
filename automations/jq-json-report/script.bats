#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/script.sh"
  # Fake server list, test-only values.
  SERVERS="$BATS_TEST_TMPDIR/servers.json"
  cat >"$SERVERS" <<'JSON'
[
  {"name": "web01", "env": "prod", "cpu": 4, "tags": ["web"]},
  {"name": "db01", "env": "prod", "cpu": 16, "tags": ["db", "backup"]},
  {"name": "web02", "env": "dev", "cpu": 2, "owner": null}
]
JSON
}

@test "prints every column of the first item as an aligned table" {
  run bash "$SCRIPT" "$SERVERS"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "NAME   ENV   CPU  TAGS" ]
  [ "${lines[1]}" = 'web01  prod  4    ["web"]' ]
  [ "${lines[2]}" = 'db01   prod  16   ["db","backup"]' ]
  [ "${lines[3]}" = "web02  dev   2    -" ]
  [ "${#lines[@]}" -eq 4 ]
}

@test "keeps only the chosen fields, in the chosen order" {
  run bash "$SCRIPT" --fields cpu,name,owner "$SERVERS"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "CPU  NAME   OWNER" ]
  [ "${lines[1]}" = "4    web01  -" ]
  [ "${lines[3]}" = "2    web02  -" ]
}

@test "sorts by a field" {
  run bash "$SCRIPT" --fields name,cpu --sort cpu "$SERVERS"
  [ "$status" -eq 0 ]
  [ "${lines[1]}" = "web02  2" ]
  [ "${lines[3]}" = "db01   16" ]
}

@test "counts the items for each value of a field, most common first" {
  run bash "$SCRIPT" --count-by env "$SERVERS"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "ENV   COUNT" ]
  [ "${lines[1]}" = "prod  2" ]
  [ "${lines[2]}" = "dev   1" ]
}

@test "reads standard input when no file is given" {
  run bash -c "bash '$SCRIPT' --fields name <'$SERVERS'"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "NAME" ]
  [ "${lines[3]}" = "web02" ]
}

@test "prints a message for an empty array" {
  run bash -c "echo '[]' | bash '$SCRIPT'"
  [ "$status" -eq 0 ]
  [ "$output" = "no items" ]
}

@test "rejects input that is not a JSON array of objects" {
  local input
  for input in '{"name": "web01"}' '[1, 2]' '[{"name": ' 'not json'; do
    run bash -c "printf '%s' '$input' | bash '$SCRIPT'"
    [ "$status" -eq 2 ]
    [[ "$output" == *"array of objects"* ]]
  done
}

@test "rejects a missing file, unknown options and options without a value" {
  run bash "$SCRIPT" "$BATS_TEST_TMPDIR/missing.json"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" --nope "$SERVERS"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" "$SERVERS" --fields
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" --count-by env --sort cpu "$SERVERS"
  [ "$status" -eq 2 ]
}

@test "explains that jq is required when it is missing" {
  mkdir "$BATS_TEST_TMPDIR/empty-path"
  PATH="$BATS_TEST_TMPDIR/empty-path" run "$BASH" "$SCRIPT" "$SERVERS"
  [ "$status" -eq 2 ]
  [[ "$output" == *"jq is required"* ]]
}

@test "prints the usage with --help" {
  run bash "$SCRIPT" --help
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage:"* ]]
}
