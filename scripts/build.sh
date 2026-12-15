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

module_app_is_current() {
    local id=$1
    local name=$2
    local title=$3
    local dir=$APP/Contents/Applications/$name.app
    local plist=$dir/Contents/Info.plist
    [[ -x $dir/Contents/MacOS/MyCalendar && -f $plist ]] || return 1
    [[ "$(plutil -extract CFBundleIdentifier raw -o - $plist 2>/dev/null)" == "com.xiaoqinfan.mycalendar.$id" ]] || return 1
    [[ "$(plutil -extract CFBundleDisplayName raw -o - $plist 2>/dev/null)" == "$title" ]]
}

make_module_app() {
    local id=$1
    local name=$2
    local title=$3
    local dir=$APP/Contents/Applications/$name.app
    mkdir -p $dir/Contents/MacOS $dir/Contents/Resources
    cp $BIN $dir/Contents/MacOS/MyCalendar
    cp Resources/AppIcon.icns $dir/Contents/Resources/
    sed -e "s/__ID__/$id/g" -e "s/__TITLE__/$title/g" scripts/ModuleInfo.plist > $dir/Contents/Info.plist
    codesign --force --sign - $dir >/dev/null 2>&1 || echo "⚠️ 签名失败（不影响本机运行）"
}

bundle_is_current() {
    [[ -f $BIN && ! .build/release/MyCalendar -nt $BIN ]] || return 1
    (( $(stat -f %z $BIN) < $(stat -f %z .build/release/MyCalendar) )) || return 1
    cmp -s scripts/Info.plist $APP/Contents/Info.plist || return 1
    cmp -s Resources/AppIcon.icns $RES/AppIcon.icns || return 1
    diff -qr Resources/Sounds $RES/Sounds >/dev/null 2>&1 || return 1
    module_app_is_current travel Travel 旅行 || return 1
    module_app_is_current album Album 暗房 || return 1
    module_app_is_current books Books 书房 || return 1
    module_app_is_current research Research 科研 || return 1
    [[ ! scripts/ModuleInfo.plist -nt $APP/Contents/Applications/Travel.app/Contents/Info.plist ]]
}

if ! bundle_is_current; then
    rm -rf $APP
    mkdir -p $APP/Contents/MacOS $RES
    cp .build/release/MyCalendar $BIN
    strip -x $BIN
    cp scripts/Info.plist $APP/Contents/Info.plist
    cp Resources/AppIcon.icns $RES/
    cp -R Resources/Sounds $RES/
    make_module_app travel Travel 旅行
    make_module_app album Album 暗房
    make_module_app books Books 书房
    make_module_app research Research 科研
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
