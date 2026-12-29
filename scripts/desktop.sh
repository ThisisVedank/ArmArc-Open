#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build.sh
./scripts/engine.sh
./scripts/library.sh
(cd desktop && ../.tools/blood build --release -o ../bin/armarc-desktop)

# Build and sign the entire tree before replacing an earlier local build.
stage=$(mktemp -d "$PWD/build/pack-XXXXXXXX")
app="$stage/ArmArc.app"
contents="$app/Contents"
resources="$contents/Resources"
mkdir -p "$contents/MacOS" "$resources/bin" "$resources/library/art" \
  "$resources/games/aster" "$resources/games/skyline" "$resources/fixtures" "$resources/holdouts"
install -m755 bin/armarc-library "$contents/MacOS/ArmArc"
for tool in armarc armarc-engine armarc-compat armarc-desktop; do
    install -m755 "bin/$tool" "$resources/bin/$tool"
    /usr/bin/codesign --force --sign - --identifier "com.vedankpurohit.armarc.$tool" "$resources/bin/$tool"
done
cp bin/ArmArc.icns "$resources/"
mkdir -p "$resources/Notices/Blood" "$resources/Notices/MacNative"
cp LICENSE NOTICE.md "$resources/Notices/"
cp vendor/macnative/LICENSE "$resources/Notices/MacNative/"
cp .tools/{LICENSE,THIRD-PARTY-NOTICES.md,UNICODE-LICENSE.txt} "$resources/Notices/Blood/"
cp fixtures/arithmetic.exe "$resources/fixtures/"
cp holdouts/byte_order.exe "$resources/holdouts/"
cp games/skyline/prism.exe "$resources/games/skyline/"
cp games/aster/aster.exe "$resources/games/aster/"
cp library/art/{prism,aster}.png "$resources/library/art/"
# A development build may remember its own verified Wine install. Portable
# builds omit machine-specific paths and never redistribute another engine.
wine="$PWD/.tools/compat/11.23/Wine Devel.app/Contents/Resources/wine/bin/wine"
if [[ ${ARMARC_PORTABLE:-0} != 1 && -x $wine && ! -L $wine ]]; then
    /usr/bin/codesign --verify --strict "$wine"
    printf '%s' "$wine" > "$resources/OptionalWine.txt"
fi
cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.vedankpurohit.armarc</string>
<key>CFBundleExecutable</key><string>ArmArc</string>
<key>CFBundleName</key><string>ArmArc</string>
<key>CFBundleIconFile</key><string>ArmArc.icns</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.5.0</string>
<key>CFBundleVersion</key><string>5</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
"$contents/MacOS/ArmArc" --validate
(cd "$resources" && ./bin/armarc-desktop --validate)
dest="$PWD/build/ArmArc.app"
if [[ -e $dest || -L $dest ]]; then
    [[ -d $dest && ! -L $dest && $(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist") == com.vedankpurohit.armarc ]] ||
        { echo "Refusing to replace an unrelated app at $dest." >&2; exit 1; }
    mv "$dest" "$stage/previous.app"
fi
mv "$app" "$dest"
echo "$dest"
