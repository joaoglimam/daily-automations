#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/script.sh"
  CONFIG="$BATS_TEST_TMPDIR/sshd_config"
}

hardened() {
  cat >"$CONFIG" <<'CONF'
# Hardened example, test-only.
PermitRootLogin no
PasswordAuthentication no
PermitEmptyPasswords no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
X11Forwarding no
MaxAuthTries 3
LoginGraceTime 30
CONF
}

@test "passes every rule for a hardened config" {
  hardened
  run bash "$SCRIPT" "$CONFIG"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "RESULT  RULE                          EXPECTED  ACTUAL" ]
  [ "${lines[1]}" = "PASS    PermitRootLogin               no        no" ]
  [ "${lines[7]}" = "PASS    MaxAuthTries                  <= 4      3" ]
  [ "${lines[9]}" = "8 passed, 0 failed" ]
}

@test "uses the sshd defaults for options that are not set, and fails the weak ones" {
  echo "# nothing set" >"$CONFIG"
  run bash "$SCRIPT" "$CONFIG"
  [ "$status" -eq 1 ]
  [ "${lines[1]}" = "FAIL    PermitRootLogin               no        prohibit-password (default)" ]
  [ "${lines[2]}" = "FAIL    PasswordAuthentication        no        yes (default)" ]
  [ "${lines[3]}" = "PASS    PermitEmptyPasswords          no        no (default)" ]
  [ "${lines[9]}" = "3 passed, 5 failed" ]
}

@test "keeps the first value, as sshd does" {
  hardened
  echo "PasswordAuthentication yes" >>"$CONFIG"
  run bash "$SCRIPT" "$CONFIG"
  [ "$status" -eq 0 ]
}

@test "reads keywords and values in any case, with = and tabs" {
  hardened
  sed -i 's/^PasswordAuthentication no/passwordauthentication=No/; s/^MaxAuthTries 3/MAXAUTHTRIES\t3/' "$CONFIG"
  run bash "$SCRIPT" "$CONFIG"
  [ "$status" -eq 0 ]
}

@test "ignores settings inside Match blocks" {
  hardened
  printf 'Match User deploy\n    PasswordAuthentication yes\n' >>"$CONFIG"
  run bash "$SCRIPT" "$CONFIG"
  [ "$status" -eq 0 ]
}

@test "follows Include in place, so an included file can override later lines" {
  mkdir "$BATS_TEST_TMPDIR/sshd_config.d"
  echo "PasswordAuthentication yes" >"$BATS_TEST_TMPDIR/sshd_config.d/50-cloud-init.conf"
  hardened
  # Like Ubuntu's default: the Include comes first, so its files win over the lines below it.
  { echo "Include sshd_config.d/*.conf"; cat "$CONFIG"; } >"$CONFIG.new"
  mv "$CONFIG.new" "$CONFIG"
  run bash "$SCRIPT" "$CONFIG"
  [ "$status" -eq 1 ]
  [ "${lines[2]}" = "FAIL    PasswordAuthentication        no        yes" ]
}

@test "converts LoginGraceTime units and accepts the old ChallengeResponseAuthentication name" {
  hardened
  sed -i 's/^LoginGraceTime 30/LoginGraceTime 1m/; s/^KbdInteractiveAuthentication no/ChallengeResponseAuthentication no/' "$CONFIG"
  run bash "$SCRIPT" "$CONFIG"
  [ "$status" -eq 0 ]
  [ "${lines[8]}" = "PASS    LoginGraceTime                <= 60     1m" ]

  sed -i 's/^LoginGraceTime 1m/LoginGraceTime 2m/' "$CONFIG"
  run bash "$SCRIPT" "$CONFIG"
  [ "$status" -eq 1 ]
}

@test "shows only the failures with -q" {
  echo "PermitRootLogin yes" >"$CONFIG"
  run bash "$SCRIPT" -q "$CONFIG"
  [ "$status" -eq 1 ]
  [ "${lines[1]}" = "FAIL    PermitRootLogin               no        yes" ]
  [[ "$output" != *"PASS"* ]]
}

@test "rejects a missing file and unknown options with exit code 2" {
  run bash "$SCRIPT" "$BATS_TEST_TMPDIR/missing"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" -x "$CONFIG"
  [ "$status" -eq 2 ]
}

@test "prints the usage with -h" {
  run bash "$SCRIPT" -h
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage:"* ]]
}
