#!/bin/zsh

source_hash() {
    local files=(${(f)"$(find "$@" -name '*.swift')"})
    files+=(Package.swift)
    files+=(${(f)"$(find scripts -maxdepth 1 -name '*.sh')"})
    local swiftc=$(xcrun --find swiftc 2>/dev/null || whence -p swiftc)
    { stat -L -f '%m %z' "$swiftc"; print -r -- "$SDKROOT"; print -l -- $files; cat -- $files } | shasum -a 256 | cut -d' ' -f1
}
