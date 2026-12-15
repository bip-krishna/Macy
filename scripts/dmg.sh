#!/bin/zsh
# Build a fresh release without copying the local dist folder into the disk image.
set -euo pipefail
cd "${0:a:h:h}"
mkdir -p .build dist
work=$(mktemp -d "$PWD/.build/mochi-dmg.XXXXXXXX")
volume="$work/volume"
mount="$work/check"
mkdir "$volume" "$mount"
mounted=0
finish_image() {
  if (( mounted )); then
    hdiutil detach "$mount" -quiet || return 1
  fi
  # Only the temporary build folder created by this invocation.
  [[ "$work" == "$PWD/.build/mochi-dmg."* ]] && rm -rf -- "$work"
}
trap finish_image EXIT

MOCHI_OUTPUT_DIR="$work/product" scripts/package.sh
app="$work/product/Mochi.app"
version=$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")
archs=$(lipo -archs "$app/Contents/MacOS/Mochi")
name="Mochi-${version}-${archs// /-}.dmg"
ditto --noextattr --norsrc --noacl --noqtn "$app" "$volume/Mochi.app"
ln -s /Applications "$volume/Applications"
cp Resources/ReadMe.txt "$volume/Read Me.txt"
codesign --verify --strict "$volume/Mochi.app"
hdiutil create -quiet -fs HFS+ -format UDZO -volname "Mochi $version" -srcfolder "$volume" "$work/$name"
hdiutil verify "$work/$name"
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount" "$work/$name"
mounted=1
codesign --verify --deep --strict --verbose=2 "$mount/Mochi.app"
cmp "$mount/Mochi.app/Contents/MacOS/Mochi" "$app/Contents/MacOS/Mochi"
cmp "$mount/Read Me.txt" Resources/ReadMe.txt
[[ "$(readlink "$mount/Applications")" == "/Applications" ]]
hdiutil detach -quiet "$mount"
mounted=0
mv -f "$work/$name" "dist/$name"
(cd dist && shasum -a 256 "$name" > "$name.sha256" && shasum -a 256 -c "$name.sha256")
echo "Verified dist/$name"
