#!/bin/zsh

source_hash() {
    local files=(${(f)"$(find "$@" -name '*.swift')"})
    files+=(Package.swift)
    files+=(${(f)"$(find scripts -maxdepth 1 -type f)"})
    files+=(${(f)"$(find Resources -type f)"})
    { swift --version; print -r -- "$SDKROOT"; print -l -- $files; cat -- $files } | shasum -a 256 | cut -d' ' -f1
}
