#!/bin/zsh
set -euo pipefail
cd "${0:a:h:h}"
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
mkdir -p .build/ModuleCache docs/assets
xcrun swiftc -swift-version 6 -default-isolation MainActor -target "$(uname -m)-apple-macosx14.0" \
  -module-cache-path "$PWD/.build/ModuleCache" Sources/Macy/PetSprite.swift Sources/Macy/PetArtwork.swift \
  scripts/PetGallery.swift -o .build/make-gallery
.build/make-gallery
