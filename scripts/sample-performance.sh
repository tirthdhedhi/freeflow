#!/bin/zsh
set -euo pipefail
# Samples process metadata only. Never captures or records audio.
pid="${1:?Usage: sample-performance.sh PID [samples]}"
count="${2:-60}"
[[ "$pid" == <-> && "$count" == <-> && "$count" -gt 0 ]] || exit 2
print 'timestamp,pid,cpu_percent,rss_kib'
for ((i=0; i<count; i++)); do
    values=$(ps -p "$pid" -o pid=,%cpu=,rss= | xargs)
    [[ -n "$values" ]] || exit 1
    print "$(date -u +%FT%TZ),${values// /,}"
    sleep 1
done
