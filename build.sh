#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="build/XHS发帖助手.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
if [ ! -f post.json ]; then
  swift -module-cache-path "$PWD/build/cache" Demo.swift
  cp example.json post.json
fi
cp Info.plist "$app/Contents/"
cp post.json fill.js "$app/Contents/Resources/"
swiftc -module-cache-path "$PWD/build/cache" main.swift Web.swift test.swift -o "$app/Contents/MacOS/PostDesk"
codesign --force --sign - "$app"
codesign --verify "$app"
"$app/Contents/MacOS/PostDesk" --check
