#!/bin/zsh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="$ROOT/MyCalendar.app/Contents/MacOS/MyCalendar"
[[ -x $BIN ]] || "$ROOT/scripts/build.sh" --no-install >&2
exec "$BIN" travel "$@"
