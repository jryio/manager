#!/usr/bin/env bash
# pppc-profile.sh — export this Mac's privacy grants (Accessibility, Full Disk
# Access, Input Monitoring, Screen Recording) as a PPPC configuration profile.
#
#   scripts/pppc-profile.sh > modules/darwin/assets/pppc.mobileconfig
#
# macOS honours PPPC payloads only when an MDM server delivers them; a
# double-clicked profile is rejected. Screen Recording can never be
# pre-granted -- the payload can only let the user approve it without admin
# rights. Needs Full Disk Access for the terminal (it reads the system TCC
# database). Grants for apps that are no longer installed are skipped.
set -euo pipefail

db="/Library/Application Support/com.apple.TCC/TCC.db"

# bundle id -> path for every app bundle, including helpers nested inside
# apps (Spotlight misses many of those).
index=$(mktemp)
trap 'rm -f "$index"' EXIT
find /Applications "$HOME/Applications" "/Library/Application Support" "$HOME/Library/Application Support" \
  -maxdepth 7 -name '*.app' -prune -print 2>/dev/null | while IFS= read -r app; do
  id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null) || continue
  printf '%s\t%s\n' "$id" "$app"
done >"$index" || true # find exits 1 on unreadable Library dirs
# nested helpers live inside .app bundles, which -prune skips; add them too
find /Applications -path '*.app/Contents/*' -name '*.app' -maxdepth 8 2>/dev/null | while IFS= read -r app; do
  id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null) || continue
  printf '%s\t%s\n' "$id" "$app"
done >>"$index" || true

app_path() {
  awk -F'\t' -v id="$1" '$1 == id { print $2; exit }' "$index"
}

entry() { # service identifier type path
  local req
  req=$(codesign -dr - "$4" 2>&1 | sed -n 's/^designated => //p')
  [ -n "$req" ] || return 0
  local auth="<key>Authorization</key><string>Allow</string>"
  [ "$1" = ScreenCapture ] && auth="<key>Authorization</key><string>AllowStandardUserToSetSystemService</string>"
  cat <<EOF
          <dict>
            <key>Identifier</key><string>$2</string>
            <key>IdentifierType</key><string>$3</string>
            <key>CodeRequirement</key><string>$(printf '%s' "$req" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')</string>
            $auth
          </dict>
EOF
}

services=""
for key in Accessibility SystemPolicyAllFiles ListenEvent ScreenCapture; do
  tcc=kTCCService$key
  entries=""
  while IFS='|' read -r client client_type; do
    if [ "$client_type" = 0 ]; then
      path=$(app_path "$client")
      [ -n "$path" ] || continue
      entries+=$(entry "$key" "$client" bundleID "$path")$'\n'
    else
      [ -e "$client" ] || continue
      entries+=$(entry "$key" "$client" path "$client")$'\n'
    fi
  done < <(sqlite3 "$db" "select client, client_type from access where service='$tcc' and auth_value=2 order by client")
  [ -n "$entries" ] || continue
  services+="        <key>$key</key>"$'\n'"        <array>"$'\n'"$entries        </array>"$'\n'
done

host=$(scutil --get LocalHostName)
cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>PayloadType</key><string>Configuration</string>
  <key>PayloadVersion</key><integer>1</integer>
  <key>PayloadIdentifier</key><string>manager.pppc</string>
  <key>PayloadUUID</key><string>6F0C2B9E-3B1D-4C7E-9A51-2D8E4F1A7C30</string>
  <key>PayloadDisplayName</key><string>Privacy grants (exported from $host)</string>
  <key>PayloadScope</key><string>System</string>
  <key>PayloadContent</key>
  <array>
    <dict>
      <key>PayloadType</key><string>com.apple.TCC.configuration-profile-policy</string>
      <key>PayloadVersion</key><integer>1</integer>
      <key>PayloadIdentifier</key><string>manager.pppc.policy</string>
      <key>PayloadUUID</key><string>9A3E5D21-7C44-4B0F-8E62-1F5C3A9D0B47</string>
      <key>Services</key>
      <dict>
$services      </dict>
    </dict>
  </array>
</dict>
</plist>
EOF
