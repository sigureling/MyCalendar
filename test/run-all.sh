#!/bin/zsh
[ -n "${ZSH_VERSION:-}" ] || exec /bin/zsh "$0" "$@"
set -euo pipefail
cd "$(dirname "$0")/.."

t0=$SECONDS

echo "════════ 1/3  构建 App ════════"
./scripts/build.sh --no-install
export MYCAL_APP_READY=1

echo ""
echo "════════ 2/3  Swift 单元/功能测试 ════════"
./scripts/test.sh

echo ""
echo "════════ 3/3  真实 App 验收测试 ════════"
./test/acceptance.sh

echo ""
echo "🎉 全部通过（用时 $((SECONDS - t0)) 秒）"
