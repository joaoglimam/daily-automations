#!/usr/bin/env bash
# Back up a folder to a timestamped tar.gz and keep only the newest backups.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: script.sh --source DIR --dest DIR [--keep N]

Creates DEST/<folder>-YYYYMMDD-HHMMSS.tar.gz (UTC), then deletes the oldest
backups of the same folder until N are left.

  --source DIR  folder to back up
  --dest DIR    where the backups are stored (created if it does not exist)
  --keep N      how many backups to keep, 1 to 9999 (default: 7)
  -h, --help    show this help

Exit codes: 0 success, 1 the backup failed, 2 wrong options.
USAGE
}

usage_error() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

# Create the archive under a temporary name, so a failed run never leaves
# a broken file that looks like a good backup.
create_backup() {
  local source=$1 archive=$2
  local partial="$archive.partial"

  if [[ -e "$archive" ]]; then
    echo "error: $archive already exists" >&2
    return 1
  fi
  # Written through stdout because tar -f reads "C:/..." as a remote host.
  if ! tar -cz -f - -C "$(dirname "$source")" -- "$(basename "$source")" >"$partial"; then
    rm -f -- "$partial"
    echo "error: could not back up $source" >&2
    return 1
  fi
  mv -- "$partial" "$archive"
  echo "CREATED  $(basename "$archive")"
}

# Delete the oldest backups of one folder. The timestamp pattern protects
# every other file in the destination.
rotate_backups() {
  local dest=$1 name=$2 keep=$3
  local backups i

  # Bash sorts the matches by name, which is also oldest to newest.
  backups=("$dest/$name"-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9].tar.gz)
  for ((i = 0; i < ${#backups[@]} - keep; i++)); do
    rm -- "${backups[i]}"
    echo "DELETED  $(basename "${backups[i]}")"
  done
}

main() {
  local source="" dest="" keep=7 name

  while (($# > 0)); do
    case "$1" in
      -h | --help)
        usage
        return 0
        ;;
      --source | --dest | --keep)
        (($# >= 2)) || usage_error "$1 needs a value"
        case "$1" in
          --source) source=$2 ;;
          --dest) dest=$2 ;;
          --keep) keep=$2 ;;
        esac
        shift 2
        ;;
      *) usage_error "unknown option: $1" ;;
    esac
  done

  [[ -n "$source" && -n "$dest" ]] || usage_error "--source and --dest are required"
  [[ "$keep" =~ ^[1-9][0-9]{0,3}$ ]] || usage_error "--keep must be a number from 1 to 9999"
  [[ -d "$source" ]] || usage_error "not a folder: $source"

  # Full paths, so "." has a real name and the two folders can be compared.
  source=$(realpath -- "$source")
  dest=$(realpath -m -- "$dest")
  [[ "$dest/" != "${source%/}/"* ]] || usage_error "the destination is inside the source"

  mkdir -p -- "$dest"
  name=$(basename "$source")
  create_backup "$source" "$dest/$name-$(date -u +%Y%m%d-%H%M%S).tar.gz"
  rotate_backups "$dest" "$name" "$keep"
}

main "$@"
