#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/script.sh"
}

@test "prints the default greeting" {
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "Hello from __SLUG__" ]
}

@test "greets the given name" {
  run bash "$SCRIPT" example
  [ "$status" -eq 0 ]
  [ "$output" = "Hello from example" ]
}

@test "rejects an unknown option" {
  run bash "$SCRIPT" --nope
  [ "$status" -eq 2 ]
}
