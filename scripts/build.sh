#!/bin/zsh
[ -n "${ZSH_VERSION:-}" ] || exec /bin/zsh "$0" "$@"
set -euo pipefail
cd "$(dirname "$0")/.."
export SDKROOT=${SDKROOT:-/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk}

[[ $# -eq 0 || ( $# -eq 1 && "$1" == "--no-install" ) ]] || {
    echo "用法：$0 [--no-install]"; exit 1
}

APP=MyCalendar.app
BIN=$APP/Contents/MacOS/MyCalendar
RES=$APP/Contents/Resources

echo "▶ swift build -c release"
source scripts/common.sh

HASH=$(source_hash src features app)
STAMP=.build/source-hash
if [[ -f $STAMP && "$(<$STAMP)" == "$HASH" && -x .build/release/MyCalendar ]]; then
    echo "（源码未变，跳过编译）"
else
    swift build -c release --disable-index-store
    print -r -- $HASH > $STAMP
fi

bundle_is_current() {
    [[ -f $BIN && ! .build/release/MyCalendar -nt $BIN ]] || return 1
    (( $(stat -f %z $BIN) < $(stat -f %z .build/release/MyCalendar) )) || return 1
    cmp -s scripts/Info.plist $APP/Contents/Info.plist || return 1
    cmp -s Resources/AppIcon.icns $RES/AppIcon.icns || return 1
    diff -qr Resources/Sounds $RES/Sounds >/dev/null 2>&1 || return 1
}

if ! bundle_is_current; then
    rm -rf $APP
    mkdir -p $APP/Contents/MacOS $RES
    cp .build/release/MyCalendar $BIN
    strip -x $BIN
    cp scripts/Info.plist $APP/Contents/Info.plist
    cp Resources/AppIcon.icns $RES/
    cp -R Resources/Sounds $RES/
    codesign --force --sign - $APP >/dev/null 2>&1 || echo "⚠️ 签名失败（不影响本机运行）"
fi

if [[ "${1:-}" == "--no-install" ]]; then
    echo "✅ 构建完成：$(pwd)/$APP"
    exit 0
fi

LINK=/Applications/$APP
if [[ -e $LINK && ! -L $LINK ]]; then
    echo "⚠️ $LINK 已存在且不是链接，未覆盖（如需请手动处理）"
elif ln -sfn "$(pwd)/$APP" $LINK; then
    echo "✅ 已安装：$LINK → $(readlink $LINK)"
else
    echo "⚠️ 无法写入 $LINK（权限？），构建产物在 $(pwd)/$APP"
fi

echo "✅ 构建完成：$(pwd)/$APP"
