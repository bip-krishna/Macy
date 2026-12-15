#!/bin/zsh
set -euo pipefail
cd "${0:a:h:h}"
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
scripts/swift.sh build -c release
bundle="${MOCHI_OUTPUT_DIR:-$PWD/dist}/Mochi.app"
mkdir -p "$bundle/Contents/"{MacOS,Resources}
cp Resources/Info.plist "$bundle/Contents/"
cp .build/release/Mochi "$bundle/Contents/MacOS/Mochi.next"
xcrun strip -S -x "$bundle/Contents/MacOS/Mochi.next"
mv -f "$bundle/Contents/MacOS/Mochi.next" "$bundle/Contents/MacOS/Mochi"
xcrun swiftc -swift-version 6 -default-isolation MainActor -target "$(uname -m)-apple-macosx14.0" \
  -module-cache-path "$PWD/.build/ModuleCache" Sources/Mochi/MochiCat.swift scripts/Icon.swift -o .build/make-icon
.build/make-icon .build/Mochi.iconset
iconutil --convert icns .build/Mochi.iconset --output "$bundle/Contents/Resources/Mochi.icns"
plutil -lint "$bundle/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict "$bundle"
echo "Ready at $bundle"
