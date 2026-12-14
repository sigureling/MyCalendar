#!/bin/zsh
[ -n "${ZSH_VERSION:-}" ] || exec /bin/zsh "$0" "$@"
set -euo pipefail
cd "$(dirname "$0")/.."
export SDKROOT=${SDKROOT:-/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk}

FW=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
UL=/Library/Developer/CommandLineTools/Library/Developer/usr/lib
flags=()
if [[ -d $FW/Testing.framework ]]; then
    flags=(
        -Xswiftc -F -Xswiftc $FW
        -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
        -Xlinker -rpath -Xlinker $FW
        -Xlinker -rpath -Xlinker $UL
    )
fi

source scripts/common.sh

targets=(${(f)"$(sed -nE 's/.*\.testTarget\(name: "([^"]+)".*/\1/p' Package.swift)"})
if (( ${#targets} == 0 )); then
    echo "❌ 未在 Package.swift 找到测试 target"
    exit 1
fi
bins=()
for target in $targets; do
    bins+=(".build/debug/$target.xctest/Contents/MacOS/$target")
done
HASH=$(source_hash src features app test)
STAMP=.build/test-hash
stale=0
for bin in $bins; do
    [[ -x $bin ]] || stale=1
done
if [[ ! -f $STAMP || "$(<$STAMP)" != "$HASH" || $stale -eq 1 ]]; then
    echo "▶ 编译测试目标"
    swift build --build-tests --disable-index-store "${flags[@]}"
    print -r -- $HASH > $STAMP
fi

SWIFT=$(xcrun --find swift 2>/dev/null || whence -p swift)
HELPER=${SWIFT:h:h}/libexec/swift/pm/swiftpm-testing-helper
if [[ ! -x $HELPER ]]; then
    exec swift test --no-parallel --skip-build "${flags[@]}" "$@"
fi

export DYLD_FRAMEWORK_PATH=$FW${DYLD_FRAMEWORK_PATH:+:$DYLD_FRAMEWORK_PATH}
export DYLD_LIBRARY_PATH=$PWD/.build/debug:$UL${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}

tmp=$(mktemp -d "${TMPDIR:-/tmp}/mycal-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
pids=()
for target in $targets; do
    bundle=$PWD/.build/debug/$target.xctest/Contents/MacOS/$target
    "$HELPER" --test-bundle-path "$bundle" --no-parallel "$@" "$bundle" --testing-library swift-testing > "$tmp/$target.log" 2>&1 &
    pids+=($!)
done

fail_code=0
for (( i = 1; i <= ${#targets}; i++ )); do
    target=$targets[i]
    rc=0
    wait $pids[i] || rc=$?
    cat "$tmp/$target.log"
    (( rc == 0 || rc == 69 )) || { fail_code=$rc; echo "❌ $target 失败（退出码 $rc）"; }
done
exit $fail_code
