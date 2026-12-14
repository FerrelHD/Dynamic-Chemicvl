#!/bin/bash
set -e

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"

SDK_PATH=$(xcrun --show-sdk-path)
APP_NAME="NotchFlow"
VERSION="1.0.0"
OUTPUT="DynamicIslandMac"
HOST_ARCH="$(uname -m)"
HOST_TARGET="${HOST_ARCH}-apple-macos12.0"

# Wraps a compiled binary into $APP_NAME.app and ad-hoc signs it.
bundle_app() {
    APP_BUNDLE="$APP_NAME.app"
    rm -rf "$APP_BUNDLE"
    mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
    cp "$1" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
    cp Resources/Info.plist "$APP_BUNDLE/Contents/Info.plist"
    cp Resources/AppIcon.icns "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
    cp Resources/MascotHand*.png "$APP_BUNDLE/Contents/Resources/"
    chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
    echo "🔏 Ad-hoc code signing $APP_BUNDLE..."
    codesign --force --deep -s - "$APP_BUNDLE"
}

run_check() {
    local name="$1"
    shift
    echo "🧪 Running $name..."
    swiftc -Onone -sdk "$SDK_PATH" -target "$HOST_TARGET" "$@" -o ".build/tests/$name"
    ".build/tests/$name"
}

case "$1" in
  run)
    echo "🔨 Compiling $APP_NAME for local architecture..."
    swiftc -O -sdk "$SDK_PATH" -target "$HOST_TARGET" Sources/DynamicIslandMac/*.swift -o "$OUTPUT"
    echo "🚀 Launching $APP_NAME..."
    ./"$OUTPUT"
    ;;
  build)
    echo "🔨 Compiling $APP_NAME..."
    swiftc -O -sdk "$SDK_PATH" -target "$HOST_TARGET" Sources/DynamicIslandMac/*.swift -o "$OUTPUT"
    echo "✅ Successfully built: $DIR/$OUTPUT ($(du -h "$OUTPUT" | cut -f1))"
    ;;
  dev)
    # Fast preview: unoptimized, host arch only, bundled and relaunched. Not for distribution.
    echo "⚡ Dev build (-Onone, $HOST_ARCH)..."
    mkdir -p .build/dev
    swiftc -Onone -sdk "$SDK_PATH" -target "$HOST_TARGET" Sources/DynamicIslandMac/*.swift -o .build/dev/$APP_NAME
    bundle_app .build/dev/$APP_NAME
    pkill -x "$APP_NAME" || true
    sleep 1
    open "$APP_NAME.app"
    echo "✅ Dev build running: $DIR/$APP_NAME.app"
    ;;
  test)
    mkdir -p .build/tests
    run_check BrightnessCheck Sources/DynamicIslandMac/BrightnessService.swift Tests/BrightnessCheck.swift
    run_check CalendarSyncCheck Sources/DynamicIslandMac/CalendarSyncService.swift Tests/CalendarSyncCheck.swift
    run_check CameraMirrorCheck Sources/DynamicIslandMac/CameraMirrorService.swift Tests/CameraMirrorCheck.swift
    run_check ColorFormattingCheck Sources/DynamicIslandMac/ColorPickerService.swift Tests/ColorFormattingCheck.swift
    run_check DominantColorCheck Sources/DynamicIslandMac/DominantColor.swift Tests/DominantColorCheck.swift
    run_check DownloadsWatcherCheck Sources/DynamicIslandMac/DownloadsWatcherService.swift Tests/DownloadsWatcherCheck.swift
    run_check LyricTimelineCheck Sources/DynamicIslandMac/LyricTimeline.swift Tests/LyricTimelineCheck.swift
    run_check MediaLyricsCheck Sources/DynamicIslandMac/TitleMatching.swift Sources/DynamicIslandMac/LyricTimeline.swift Sources/DynamicIslandMac/PlaybackSync.swift Sources/DynamicIslandMac/LyricsService.swift Sources/DynamicIslandMac/MediaService.swift Tests/MediaLyricsCheck.swift
    run_check PixelSpriteCheck Sources/DynamicIslandMac/PixelSprite.swift Tests/PixelSpriteCheck.swift
    run_check PlaybackSyncCheck Sources/DynamicIslandMac/PlaybackSync.swift Tests/PlaybackSyncCheck.swift
    APP_SOURCES=()
    for f in Sources/DynamicIslandMac/*.swift; do
        [ "$(basename "$f")" = "main.swift" ] && continue
        APP_SOURCES+=("$f")
    done
    run_check CalendarGridCheck "${APP_SOURCES[@]}" Tests/CalendarGridCheck.swift
    run_check NotificationParserCheck "${APP_SOURCES[@]}" Tests/NotificationParserCheck.swift
    echo "✅ All 12 checks passed!"
    ;;
  universal)
    echo "🔨 Compiling Universal Binary (x86_64 + arm64)..."
    mkdir -p .build/x86_64 .build/arm64 .build/universal
    swiftc -O -sdk "$SDK_PATH" -target "x86_64-apple-macos12.0" Sources/DynamicIslandMac/*.swift -o .build/x86_64/$APP_NAME
    swiftc -O -sdk "$SDK_PATH" -target "arm64-apple-macos12.0" Sources/DynamicIslandMac/*.swift -o .build/arm64/$APP_NAME
    lipo -create -output .build/universal/$APP_NAME .build/x86_64/$APP_NAME .build/arm64/$APP_NAME
    echo "✅ Created Universal Binary: .build/universal/$APP_NAME"
    file .build/universal/$APP_NAME
    ;;
  app)
    echo "📦 Building $APP_NAME.app bundle (Universal Binary)..."
    $0 universal
    
    bundle_app .build/universal/$APP_NAME
    echo "✅ $APP_BUNDLE created successfully!"
    ;;
  dmg)
    echo "💿 Creating DMG Installer for $APP_NAME $VERSION..."
    $0 app
    
    DMG_NAME="$APP_NAME-$VERSION.dmg"
    STAGING_DIR=".build/dmg_staging"
    rm -rf "$STAGING_DIR" "$DMG_NAME"
    mkdir -p "$STAGING_DIR"
    
    cp -R "$APP_NAME.app" "$STAGING_DIR/"
    ln -s /Applications "$STAGING_DIR/Applications"
    
    hdiutil create -volname "$APP_NAME" -srcfolder "$STAGING_DIR" -ov -format UDZO "$DMG_NAME"
    rm -rf "$STAGING_DIR"
    
    echo "🎉 Created DMG: $DIR/$DMG_NAME ($(du -h "$DMG_NAME" | cut -f1))"
    ;;
  clean)
    rm -rf "$OUTPUT" .build "$APP_NAME.app" "$APP_NAME-"*.dmg
    echo "🧹 Clean complete."
    ;;
  *)
    echo "Usage: ./build.sh [run | build | dev | test | universal | app | dmg | clean]"
    ;;
esac
