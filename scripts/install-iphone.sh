#!/bin/bash
set -euo pipefail

if [[ $# != 2 || ! $1 =~ ^[A-Z0-9]{10}$ || ! $2 =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{16}$ ]]; then
    echo "Cách dùng: bash scripts/install-iphone.sh TEAM_ID IPHONE_UDID" >&2
    exit 2
fi

cd "$(dirname "$0")/.."
team=$1
device=$2
derived="$PWD/DerivedData/iPhone"
app="$derived/Build/Products/Release-iphoneos/ClockTOEIC.app"

xcodebuild -project ClockTOEIC.xcodeproj -scheme ClockTOEIC \
    -configuration Release -destination "platform=iOS,id=$device" \
    -derivedDataPath "$derived" -allowProvisioningUpdates \
    -allowProvisioningDeviceRegistration DEVELOPMENT_TEAM="$team" build

codesign --verify --strict "$app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
xcrun devicectl device install app --device "$device" "$app"
echo "Đã cài $bundle. Đang kiểm tra mở ứng dụng…"
xcrun devicectl device process launch --device "$device" "$bundle"
