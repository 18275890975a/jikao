#!/usr/bin/env bash
# Build an UNSIGNED iOS IPA on macOS (no Apple Developer account needed).
# Usage: bash scripts/build_ipa_unsigned_macos.sh
# Output: build/AnguiCardbox-unsigned.ipa
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null 2>&1; then
  echo "flutter not found in PATH. Install Flutter 3.29.x first." >&2
  exit 1
fi

if ! command -v pod >/dev/null 2>&1; then
  echo "CocoaPods not found. Install with: sudo gem install cocoapods (or brew install cocoapods)" >&2
  exit 1
fi

echo "==> flutter pub get"
flutter pub get

echo "==> pod install"
(cd ios && pod install --repo-update)

echo "==> flutter build ios --release --no-codesign"
flutter build ios --release --no-codesign

echo "==> package unsigned IPA"
rm -rf build/ipa_payload
mkdir -p build/ipa_payload/Payload
cp -R build/ios/iphoneos/Runner.app build/ipa_payload/Payload/
(cd build/ipa_payload && zip -r -y ../AnguiCardbox-unsigned.ipa Payload)

echo "Done: build/AnguiCardbox-unsigned.ipa"
