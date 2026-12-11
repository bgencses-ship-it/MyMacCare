#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="MyMacCare"
BUILD_DIR="/tmp/MyMacCare-build/release"
APP_BUNDLE="$ROOT_DIR/dist/${APP_NAME}.app"
STAGE_BUNDLE="/tmp/MyMacCare-stage/${APP_NAME}.app"
ICONSET_DIR="/tmp/MyMacCare-icon/AppIcon.iconset"
ICNS_PATH="$STAGE_BUNDLE/Contents/Resources/AppIcon.icns"

echo "==> Building ${APP_NAME} (release)..."
cd "$ROOT_DIR"
swift build --scratch-path /tmp/MyMacCare-build -c release

echo "==> Generating Retina AppIcon.icns..."
swift "$ROOT_DIR/scripts/generate-icon.swift" "$ICONSET_DIR"

echo "==> Packaging ${STAGE_BUNDLE}..."
rm -rf "$STAGE_BUNDLE"
mkdir -p "$STAGE_BUNDLE/Contents/MacOS" "$STAGE_BUNDLE/Contents/Resources"

cp "$BUILD_DIR/$APP_NAME" "$STAGE_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$STAGE_BUNDLE/Contents/MacOS/$APP_NAME"
/usr/bin/iconutil -c icns "$ICONSET_DIR" -o "$ICNS_PATH"

cat > "$STAGE_BUNDLE/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>MyMacCare</string>
    <key>CFBundleExecutable</key>
    <string>MyMacCare</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>local.mymymaccare.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>MyMacCare</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.2.0</string>
    <key>CFBundleVersion</key>
    <string>3</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSDesktopFolderUsageDescription</key>
    <string>Allow MyMacCare to scan Desktop files in Space Lens and look for junk or threats.</string>
    <key>NSDocumentsFolderUsageDescription</key>
    <string>Allow MyMacCare to inspect Documents in Space Lens and look for junk or threats.</string>
    <key>NSDownloadsFolderUsageDescription</key>
    <string>Allow MyMacCare to scan Downloads for old DMG installers, junk, and threats.</string>
    <key>NSAppDataUsageDescription</key>
    <string>MyMacCare needs permission to find app caches, logs, and leftovers.</string>
</dict>
</plist>
EOF

# Strip detritus & ad-hoc sign outside iCloud Drive
xattr -cr "$STAGE_BUNDLE"
codesign --force --deep --sign - "$STAGE_BUNDLE"
codesign --verify --deep --strict "$STAGE_BUNDLE"

rm -rf "$APP_BUNDLE"
mkdir -p "$(dirname "$APP_BUNDLE")"
ditto --noextattr "$STAGE_BUNDLE" "$APP_BUNDLE"
touch "$APP_BUNDLE"

echo "==> Done! Launch with:"
echo "    open \"$APP_BUNDLE\""
