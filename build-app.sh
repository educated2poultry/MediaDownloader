#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
PRODUCT_NAME="MediaDownloader"
BUILD_OUTPUT_DIR="$ROOT_DIR/Build"
APP_BUNDLE_PATH="$BUILD_OUTPUT_DIR/${PRODUCT_NAME}.app"
RESOURCE_NAME="${PRODUCT_NAME}_${PRODUCT_NAME}.bundle"
ICON_SOURCE_PATH="$ROOT_DIR/Sources/${PRODUCT_NAME}/Resources/AppIcon.png"
TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mediadownloader-app.XXXXXX")"
ASSET_CATALOG_DIR="$TEMP_DIR/Assets.xcassets"
APP_ICONSET_DIR="$ASSET_CATALOG_DIR/AppIcon.appiconset"
PARTIAL_PLIST_PATH="$TEMP_DIR/AssetInfo.plist"

cleanup() {
  rm -rf "$TEMP_DIR"
}

trap cleanup EXIT

cd "$ROOT_DIR"

swift build -c release --disable-sandbox
BIN_DIR="$(swift build -c release --disable-sandbox --show-bin-path)"
EXECUTABLE_PATH="$BIN_DIR/$PRODUCT_NAME"
RESOURCE_BUNDLE_PATH="$BIN_DIR/$RESOURCE_NAME"

if [[ ! -x "$EXECUTABLE_PATH" ]]; then
  echo "Missing executable: $EXECUTABLE_PATH" >&2
  exit 1
fi

if [[ ! -d "$RESOURCE_BUNDLE_PATH" ]]; then
  echo "Missing resource bundle: $RESOURCE_BUNDLE_PATH" >&2
  exit 1
fi

if [[ ! -f "$ICON_SOURCE_PATH" ]]; then
  echo "Missing icon source: $ICON_SOURCE_PATH" >&2
  exit 1
fi

mkdir -p "$BUILD_OUTPUT_DIR"

rm -rf "$APP_BUNDLE_PATH"
mkdir -p "$APP_BUNDLE_PATH/Contents/MacOS" "$APP_BUNDLE_PATH/Contents/Resources"

cp "$EXECUTABLE_PATH" "$APP_BUNDLE_PATH/Contents/MacOS/$PRODUCT_NAME"
cp -R "$RESOURCE_BUNDLE_PATH" "$APP_BUNDLE_PATH/$RESOURCE_NAME"
cp "$ICON_SOURCE_PATH" "$APP_BUNDLE_PATH/Contents/Resources/AppIcon.png"

cat > "$APP_BUNDLE_PATH/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>MediaDownloader</string>
  <key>CFBundleIdentifier</key>
  <string>com.pita.MediaDownloader</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon.icns</string>
  <key>CFBundleIconName</key>
  <string>AppIcon</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>MediaDownloader</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.video</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

mkdir -p "$APP_ICONSET_DIR"

for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$ICON_SOURCE_PATH" --out "$APP_ICONSET_DIR/icon_${size}x${size}.png" >/dev/null
  scale2=$((size * 2))
  sips -z "$scale2" "$scale2" "$ICON_SOURCE_PATH" --out "$APP_ICONSET_DIR/icon_${size}x${size}@2x.png" >/dev/null
done

cat > "$APP_ICONSET_DIR/Contents.json" <<'JSON'
{
  "images" : [
    { "filename" : "icon_16x16.png", "idiom" : "mac", "scale" : "1x", "size" : "16x16" },
    { "filename" : "icon_16x16@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "16x16" },
    { "filename" : "icon_32x32.png", "idiom" : "mac", "scale" : "1x", "size" : "32x32" },
    { "filename" : "icon_32x32@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "32x32" },
    { "filename" : "icon_128x128.png", "idiom" : "mac", "scale" : "1x", "size" : "128x128" },
    { "filename" : "icon_128x128@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "128x128" },
    { "filename" : "icon_256x256.png", "idiom" : "mac", "scale" : "1x", "size" : "256x256" },
    { "filename" : "icon_256x256@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "256x256" },
    { "filename" : "icon_512x512.png", "idiom" : "mac", "scale" : "1x", "size" : "512x512" },
    { "filename" : "icon_512x512@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "512x512" }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
JSON

xcrun actool \
  --compile "$APP_BUNDLE_PATH/Contents/Resources" \
  --platform macosx \
  --minimum-deployment-target 12.0 \
  --app-icon AppIcon \
  --output-partial-info-plist "$PARTIAL_PLIST_PATH" \
  "$ASSET_CATALOG_DIR" >/dev/null

/usr/libexec/PlistBuddy -c "Merge $PARTIAL_PLIST_PATH" "$APP_BUNDLE_PATH/Contents/Info.plist" >/dev/null

codesign --force --deep --sign - "$APP_BUNDLE_PATH" >/dev/null 2>&1 || true
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_BUNDLE_PATH" >/dev/null 2>&1 || true
touch "$APP_BUNDLE_PATH"

echo "Built app bundle:"
echo "$APP_BUNDLE_PATH"
