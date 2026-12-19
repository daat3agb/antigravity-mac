#!/bin/zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Antigravity"
DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
BUILD_DIR="$PROJECT_DIR/.build/release"
MODULE_CACHE="/tmp/swift-module-cache"

mkdir -p "$BUILD_DIR" "$MODULE_CACHE"

ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macos12.0"

SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX12.3.sdk"
if [[ ! -d "$SDK_PATH" ]]; then
    SDK_PATH="$(xcrun --show-sdk-path)"
fi

echo "==> 1. Compiling release binary ($TARGET) with SDK $SDK_PATH..."
BIN_PATH="$BUILD_DIR/AntigravityMac"

SWIFT_FILES=(
    "$PROJECT_DIR/Sources/AntigravityMac/AntigravityMacApp.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/ContentView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Theme/AntigravityTheme.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Models/AppModels.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Services/ShellRunner.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Services/ACPClient.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Services/StreamJSONRunner.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Services/AgyCLIService.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Services/VoiceTranscriptionService.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/State/AppState.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/Components/MarkdownContentView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/Components/NativeHelpers.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/Components/OfficialPopovers.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/SidebarView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/ChatCanvasView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/FilesExplorerView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/LiveBrowserPanelView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/InspectorPaneView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/ProjectsView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/ScheduledTasksView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/CustomizationsView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/UsageAndServerView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/WebHubView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/PowertoolsView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/SettingsView.swift"
    "$PROJECT_DIR/Sources/AntigravityMac/Views/SettingsAgentPanes.swift"
)

TMPDIR=/tmp CLANG_MODULE_CACHE_PATH="$MODULE_CACHE" swiftc \
    -O \
    -parse-as-library \
    -target "$TARGET" \
    -sdk "$SDK_PATH" \
    -module-cache-path "$MODULE_CACHE" \
    -framework AppKit \
    -framework SwiftUI \
    -framework WebKit \
    -framework UniformTypeIdentifiers \
    -framework UserNotifications \
    -framework AVFoundation \
    -framework Speech \
    -o "$BIN_PATH" \
    "${SWIFT_FILES[@]}"

echo "==> 2. Preparing AppIcon.icns..."
CUSTOM_ICON="$PROJECT_DIR/Resources/AppIcon.icns"
ICON_OUT="$PROJECT_DIR/.build/AppIcon.icns"

if [[ -f "$CUSTOM_ICON" ]]; then
    echo "    Using official icon at $CUSTOM_ICON"
    cp "$CUSTOM_ICON" "$ICON_OUT"
else
ICON_GEN_SRC="$PROJECT_DIR/.build/gen_icon.swift"
ICON_GEN_BIN="$PROJECT_DIR/.build/gen_icon"

cat > "$ICON_GEN_SRC" <<'SWIFT'
import AppKit
import CoreGraphics

let outPath = CommandLine.arguments[1]
// Standard Apple ICNS PNG chunk types (macOS 10.7+ / macOS 12 Retina)
let chunks: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("ic11", 32),
    ("icp6", 64),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else { return nil }

    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.24, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.18, green: 0.28, blue: 0.62, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.16, green: 0.64, blue: 0.86, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: rect.minX, y: rect.maxY),
            end: CGPoint(x: rect.maxX, y: rect.minY),
            options: []
        )
    }

    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.22).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.02))
    let orbitRect = rect.insetBy(dx: rect.width * 0.16, dy: rect.height * 0.24)
    ctx.saveGState()
    ctx.translateBy(x: s * 0.5, y: s * 0.5)
    ctx.rotate(by: -.pi / 7)
    ctx.translateBy(x: -s * 0.5, y: -s * 0.5)
    ctx.strokeEllipse(in: orbitRect)
    ctx.restoreGState()

    let cx = s * 0.5
    let cy = s * 0.5
    let outerR = s * 0.28
    let innerR = s * 0.085
    let star = CGMutablePath()
    for i in 0..<8 {
        let angle = CGFloat(i) * (.pi / 4.0) + (.pi / 2.0)
        let r = (i % 2 == 0) ? outerR : innerR
        let pt = CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r)
        if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
    }
    star.closeSubpath()
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.addPath(star)
    ctx.fillPath()

    let sx = s * 0.70
    let sy = s * 0.69
    let sr = s * 0.06
    let smallStar = CGMutablePath()
    for i in 0..<8 {
        let angle = CGFloat(i) * (.pi / 4.0)
        let r = (i % 2 == 0) ? sr : sr * 0.35
        let pt = CGPoint(x: sx + cos(angle) * r, y: sy + sin(angle) * r)
        if i == 0 { smallStar.move(to: pt) } else { smallStar.addLine(to: pt) }
    }
    smallStar.closeSubpath()
    ctx.setFillColor(NSColor(calibratedRed: 0.68, green: 0.94, blue: 1.0, alpha: 0.95).cgColor)
    ctx.addPath(smallStar)
    ctx.fillPath()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

var bodyData = Data()
var cache: [Int: Data] = [:]
for (fourCC, size) in chunks {
    let png = cache[size] ?? renderIcon(size: size)
    guard let pngData = png else { continue }
    cache[size] = pngData
    bodyData.append(contentsOf: fourCC.utf8)
    var chunkLen = UInt32(pngData.count + 8).bigEndian
    bodyData.append(Data(bytes: &chunkLen, count: 4))
    bodyData.append(pngData)
}

var icns = Data("icns".utf8)
var totalLen = UInt32(bodyData.count + 8).bigEndian
icns.append(Data(bytes: &totalLen, count: 4))
icns.append(bodyData)
try icns.write(to: URL(fileURLWithPath: outPath))
SWIFT

TMPDIR=/tmp CLANG_MODULE_CACHE_PATH="$MODULE_CACHE" swiftc \
    -target "$TARGET" \
    -sdk "$SDK_PATH" \
    -module-cache-path "$MODULE_CACHE" \
    -framework AppKit \
    -o "$ICON_GEN_BIN" \
    "$ICON_GEN_SRC"
"$ICON_GEN_BIN" "$ICON_OUT"
fi

echo "==> 3. Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$RESOURCES_DIR/bin"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"
cp "$ICON_OUT" "$RESOURCES_DIR/AppIcon.icns"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

# Bundle standalone agy CLI inside Contents/Resources/bin/agy for all-in-one installation
AGY_SRC="${AGY_SOURCE_BIN:-$HOME/.local/bin/agy}"
if [[ ! -x "$AGY_SRC" ]]; then
    AGY_SRC="$(command -v agy || true)"
fi
if [[ -n "$AGY_SRC" && -x "$AGY_SRC" ]]; then
    echo "==> 3b. Embedding standalone agy CLI from $AGY_SRC..."
    cp -L "$AGY_SRC" "$RESOURCES_DIR/bin/agy"
    chmod +x "$RESOURCES_DIR/bin/agy"
else
    echo "Warning: agy binary not found to embed; app will fall back to system PATH."
fi

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>Antigravity</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.antigravity-mac</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Antigravity</string>
    <key>CFBundleDisplayName</key>
    <string>Antigravity</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.4.0</string>
    <key>CFBundleVersion</key>
    <string>6</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>Antigravity 需要访问麦克风以支持实时语音听写输入提示词。</string>
    <key>NSSpeechRecognitionUsageDescription</key>
    <string>Antigravity 需要使用 macOS 语音识别将你的语音实时转写为文本提示词。</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
</dict>
</plist>
PLIST

echo "==> 4. Ad-hoc signing embedded CLI & app bundle..."
if [[ -x "$RESOURCES_DIR/bin/agy" ]]; then
    codesign --force --sign - "$RESOURCES_DIR/bin/agy" || true
fi
codesign --force --deep --sign - "$APP_BUNDLE" || true

echo "==> Done! App bundle created at: $APP_BUNDLE"
