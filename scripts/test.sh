#!/bin/zsh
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

HASH=$(source_hash src features app test)
STAMP=.build/test-hash
if [[ ! -f $STAMP || "$(<$STAMP)" != "$HASH" || ! -d .build/debug ]]; then
    echo "▶ 编译测试目标"
    swift build --build-tests --disable-index-store "${flags[@]}"
    print -r -- $HASH > $STAMP
fi

exec swift test --no-parallel --skip-build "${flags[@]}" "$@"
