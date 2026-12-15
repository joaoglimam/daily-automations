#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/script.sh"
  # The space in "my app" checks the quoting in every test.
  SOURCE="$BATS_TEST_TMPDIR/my app"
  DEST="$BATS_TEST_TMPDIR/backups"
  mkdir -p "$SOURCE/config" "$DEST"
  echo "port=8080" >"$SOURCE/config/app.conf"
}

# Create empty files that look like backups from earlier days.
old_backups() {
  local day
  for day in "$@"; do
    touch "$DEST/my app-202001$day-120000.tar.gz"
  done
}

count_backups() {
  find "$DEST" -name 'my app-*.tar.gz' | wc -l
}

@test "creates an archive with a timestamp that can be restored" {
  run bash "$SCRIPT" --source "$SOURCE" --dest "$DEST"
  [ "$status" -eq 0 ]
  [[ "$output" =~ ^"CREATED  my app-"[0-9]{8}-[0-9]{6}".tar.gz"$ ]]

  mkdir "$BATS_TEST_TMPDIR/restore"
  tar -xzf "$DEST/${output#CREATED  }" -C "$BATS_TEST_TMPDIR/restore"
  [ "$(cat "$BATS_TEST_TMPDIR/restore/my app/config/app.conf")" = "port=8080" ]
}

@test "creates the destination folder when it does not exist" {
  run bash "$SCRIPT" --source "$SOURCE" --dest "$BATS_TEST_TMPDIR/new/backups"
  [ "$status" -eq 0 ]
  [ -d "$BATS_TEST_TMPDIR/new/backups" ]
}

@test "keeps only the newest backups" {
  old_backups 01 02 03
  run bash "$SCRIPT" --source "$SOURCE" --dest "$DEST" --keep 2
  [ "$status" -eq 0 ]
  [ "$(count_backups)" -eq 2 ]
  [ -e "$DEST/my app-20200103-120000.tar.gz" ]
  [[ "$output" == *"DELETED  my app-20200101-120000.tar.gz"* ]]
  [[ "$output" == *"DELETED  my app-20200102-120000.tar.gz"* ]]
}

@test "keeps seven backups by default" {
  old_backups 01 02 03 04 05 06 07 08
  run bash "$SCRIPT" --source "$SOURCE" --dest "$DEST"
  [ "$status" -eq 0 ]
  [ "$(count_backups)" -eq 7 ]
}

@test "does not delete files that are not backups of this folder" {
  touch "$DEST/notes.txt" "$DEST/my app-final.tar.gz" "$DEST/other-20200101-120000.tar.gz"
  run bash "$SCRIPT" --source "$SOURCE" --dest "$DEST" --keep 1
  [ "$status" -eq 0 ]
  [ -e "$DEST/notes.txt" ]
  [ -e "$DEST/my app-final.tar.gz" ]
  [ -e "$DEST/other-20200101-120000.tar.gz" ]
}

@test "keeps the old backups and leaves no partial file when tar fails" {
  old_backups 01 02
  mkdir "$BATS_TEST_TMPDIR/bin"
  printf '#!/usr/bin/env bash\nexit 2\n' >"$BATS_TEST_TMPDIR/bin/tar"
  chmod +x "$BATS_TEST_TMPDIR/bin/tar"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run bash "$SCRIPT" --source "$SOURCE" --dest "$DEST" --keep 1
  [ "$status" -eq 1 ]
  [ "$(count_backups)" -eq 2 ]
  [ -z "$(find "$DEST" -name '*.partial')" ]
}

@test "rejects a destination inside the source" {
  run bash "$SCRIPT" --source "$SOURCE" --dest "$SOURCE/backups"
  [ "$status" -eq 2 ]
  [[ "$output" == *"inside the source"* ]]
  [ ! -e "$SOURCE/backups" ]
}

@test "rejects a source that does not exist" {
  run bash "$SCRIPT" --source "$BATS_TEST_TMPDIR/missing" --dest "$DEST"
  [ "$status" -eq 2 ]
  [[ "$output" == *"not a folder"* ]]
}

@test "rejects an invalid --keep" {
  local value
  for value in 0 -1 abc 1.5 ""; do
    run bash "$SCRIPT" --source "$SOURCE" --dest "$DEST" --keep "$value"
    [ "$status" -eq 2 ]
  done
  [ "$(count_backups)" -eq 0 ]
}

@test "rejects missing and unknown options" {
  run bash "$SCRIPT" --source "$SOURCE"
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" --source
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" --nope
  [ "$status" -eq 2 ]
}

@test "prints the usage with --help" {
  run bash "$SCRIPT" --help
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage:"* ]]
}
