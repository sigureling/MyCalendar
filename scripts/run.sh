#!/bin/zsh
[ -n "${ZSH_VERSION:-}" ] || exec /bin/zsh "$0" "$@"
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build.sh

if pgrep -x MyCalendar >/dev/null 2>&1; then
    echo "▶ 退出旧实例"
    pkill -x MyCalendar || true
    for _ in {1..50}; do
        pgrep -x MyCalendar >/dev/null 2>&1 || break
        sleep 0.1
    done
fi

echo "▶ 启动 MyCalendar（从 /Applications 的链接启动，数据仍在项目文件夹）"
open /Applications/MyCalendar.app
