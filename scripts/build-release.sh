#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  for xc in /Applications/Xcode_16*.app /Applications/Xcode_17*.app /Applications/Xcode.app; do
    if [[ -d "$xc/Contents/Developer" ]]; then
      export DEVELOPER_DIR="$xc/Contents/Developer"
      break
    fi
  done
fi

XCODEBUILD="${DEVELOPER_DIR:+$DEVELOPER_DIR/usr/bin/}xcodebuild"
if [[ ! -x "$XCODEBUILD" ]]; then
  XCODEBUILD="xcodebuild"
fi

VERSION="${1:-$(grep MARKETING_VERSION XLock.xcodeproj/project.pbxproj | head -1 | sed 's/.*= \(.*\);/\1/')}"
DERIVED="$ROOT/build/DerivedData"
PRODUCTS="$DERIVED/Build/Products/Release"
APP="$PRODUCTS/XLock.app"
ZIP="$ROOT/XLock-${VERSION}.zip"
PKG="$ROOT/XLock-${VERSION}.pkg"
CASK_DIR="$ROOT/Casks"
CASK_FILE="$CASK_DIR/xlock.rb"

echo "==========================================="
echo "Building X Lock (XLock) ${VERSION}..."
echo "==========================================="

SIGN_IDENTITY="${CODE_SIGN_IDENTITY:-}"
if [[ -z "$SIGN_IDENTITY" ]]; then
  AUTO_ID="$(security find-identity -v -p codesigning 2>/dev/null | grep -E "Developer ID Application|Apple Development" | head -1 | sed -n 's/.*"\(.*\)".*/\1/' || true)"
  if [[ -n "$AUTO_ID" ]]; then
    SIGN_IDENTITY="$AUTO_ID"
    echo "→ Using signing identity: $SIGN_IDENTITY"
  else
    SIGN_IDENTITY="-"
    echo "→ Using ad-hoc signing identity (-)"
  fi
fi

rm -rf "$ROOT/build"
"$XCODEBUILD" \
  -project XLock.xcodeproj \
  -scheme XLock \
  -configuration Release \
  -derivedDataPath "$DERIVED" \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_ALLOWED=YES \
  build

if [[ ! -d "$APP" ]]; then
  echo "Build failed — $APP not found" >&2
  exit 1
fi

if [[ "$SIGN_IDENTITY" != "-" ]]; then
  echo "→ Re-signing $APP with $SIGN_IDENTITY..."
  codesign --force --deep --options runtime \
    --entitlements "$ROOT/XLock/XLock.entitlements" \
    --sign "$SIGN_IDENTITY" \
    "$APP"
fi

echo "→ Packaging ZIP archive..."
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
ZIP_SHA256="$(shasum -a 256 "$ZIP" | awk '{print $1}')"
echo "✓ Created $ZIP ($(du -h "$ZIP" | cut -f1)) [SHA256: $ZIP_SHA256]"

echo "→ Packaging PKG installer for Homebrew & direct installation..."
rm -f "$PKG"
pkgbuild \
  --component "$APP" \
  --identifier "com.shubhranshgupta.xlock" \
  --version "${VERSION}" \
  --install-location "/Applications" \
  "$PKG"
PKG_SHA256="$(shasum -a 256 "$PKG" | awk '{print $1}')"
echo "✓ Created $PKG ($(du -h "$PKG" | cut -f1)) [SHA256: $PKG_SHA256]"

mkdir -p "$CASK_DIR"
cat > "$CASK_FILE" <<EOF
cask "xlock" do
  version "${VERSION}"
  sha256 "${PKG_SHA256}"

  url "https://github.com/shubhransh-gupta/xlock/releases/download/v#{version}/XLock-#{version}.pkg"
  name "X Lock"
  desc "Lock keyboard & mouse behind Clear Glass or Live Glass for AI botsitting"
  homepage "https://github.com/shubhransh-gupta/xlock"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  pkg "XLock-#{version}.pkg"

  uninstall pkgutil: "com.shubhranshgupta.xlock",
            quit:    "com.shubhranshgupta.xlock"

  zap trash: [
    "~/Library/Application Support/XLock",
    "~/Library/Application Support/com.shubhranshgupta.xlock",
    "~/Library/Caches/com.shubhranshgupta.xlock",
    "~/Library/Containers/com.shubhranshgupta.xlock",
    "~/Library/Preferences/com.shubhranshgupta.xlock.plist",
  ]
end
EOF

echo "✓ Generated Homebrew Cask formula at $CASK_FILE"
echo ""
echo "Installation commands:"
echo "  brew tap shubhransh-gupta/tap"
echo "  brew install --cask xlock"
echo "or directly:"
echo "  brew install --cask shubhransh-gupta/tap/xlock"
echo "==========================================="
