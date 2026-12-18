#!/bin/sh
set -eu
app=${1:?Specify an exported Lion Slayer.app}
plist="$app/Contents/Info.plist"
test -f "$plist"
"$(dirname "$0")/build_nearby.sh" "$app/Contents/MacOS/LionNearby"
plutil -replace NSLocalNetworkUsageDescription -string 'Lion Slayer finds nearby co-op players and connects your party over Wi-Fi.' "$plist"
if ! plutil -extract NSBonjourServices json -o - "$plist" 2>/dev/null | grep -q '_lionslayer._tcp'; then
    /usr/libexec/PlistBuddy -c 'Add :NSBonjourServices array' "$plist" 2>/dev/null || true
    /usr/libexec/PlistBuddy -c 'Add :NSBonjourServices:0 string _lionslayer._tcp' "$plist"
fi
