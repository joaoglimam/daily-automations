#!/usr/bin/env bash
# Print a greeting.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: script.sh [-h] [NAME]

Prints a greeting. NAME defaults to the automation name.
EOF
}

greet() {
  printf 'Hello from %s\n' "$1"
}

main() {
  case "${1:-}" in
    -h | --help)
      usage
      ;;
    -*)
      echo "error: unknown option: $1" >&2
      usage >&2
      return 2
      ;;
    *)
      greet "${1:-__SLUG__}"
      ;;
  esac
}

main "$@"
