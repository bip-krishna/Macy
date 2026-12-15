#!/bin/zsh
set -euo pipefail
cd "${0:a:h:h}"
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
scripts/swift.sh build -c release
bundle="${MACY_OUTPUT_DIR:-$PWD/dist}/Macy.app"
mkdir -p "$bundle/Contents/"{MacOS,Resources}
cp Resources/Info.plist "$bundle/Contents/"
cp .build/release/Macy "$bundle/Contents/MacOS/Macy.next"
xcrun strip -S -x "$bundle/Contents/MacOS/Macy.next"
mv -f "$bundle/Contents/MacOS/Macy.next" "$bundle/Contents/MacOS/Macy"
xcrun swiftc -swift-version 6 -default-isolation MainActor -target "$(uname -m)-apple-macosx14.0" \
  -module-cache-path "$PWD/.build/ModuleCache" Sources/Macy/PetSprite.swift Sources/Macy/PetArtwork.swift scripts/Icon.swift -o .build/make-icon
.build/make-icon .build/Macy.iconset
iconutil --convert icns .build/Macy.iconset --output "$bundle/Contents/Resources/Macy.icns"
plutil -lint "$bundle/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict "$bundle"
echo "Ready at $bundle"
