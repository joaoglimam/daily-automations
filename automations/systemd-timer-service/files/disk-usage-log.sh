#!/usr/bin/env bash
# Print the disk usage of /, and a warning when it is above DISK_WARN_PERCENT.
# systemd sends standard output to the journal: journalctl -u disk-usage-log
set -euo pipefail

limit=${DISK_WARN_PERCENT:-85}
used=$(df -P / | awk 'NR == 2 { sub("%", "", $5); print $5 }')

echo "disk usage of /: ${used}%"
if ((used > limit)); then
  echo "WARNING: disk usage of / is ${used}%, above ${limit}%" >&2
fi
