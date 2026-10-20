#!/usr/bin/env bash
# Tests for check-google-client.sh. Run: mise run test-scripts
set -euo pipefail

CHECK="$(cd "$(dirname "$0")" && pwd)/check-google-client.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
failures=0

# make_plist <name> <client id> <client secret>
make_plist() {
  cat > "$TMP/$1.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>GoogleClientID</key><string>$2</string>
  <key>GoogleClientSecret</key><string>$3</string>
</dict>
</plist>
PLIST
}

# expect <pass|fail> <name>
expect() {
  if "$CHECK" "$TMP/$2.plist" >/dev/null 2>&1; then result=pass; else result=fail; fi
  if [[ "$result" == "$1" ]]; then
    echo "ok   $2"
  else
    echo "FAIL $2 (expected $1, got $result)"
    failures=$((failures + 1))
  fi
}

make_plist real 42-abc.apps.googleusercontent.com GOCSPX-abc
make_plist empty-id "" GOCSPX-abc
make_plist empty-secret 42-abc.apps.googleusercontent.com ""
make_plist placeholder-id 1234567890-abcdefg.apps.googleusercontent.com GOCSPX-abc
make_plist placeholder-secret 42-abc.apps.googleusercontent.com GOCSPX-replace-me
cat > "$TMP/no-keys.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict/></plist>
PLIST

expect pass real
expect fail empty-id
expect fail empty-secret
expect fail placeholder-id
expect fail placeholder-secret
expect fail no-keys
expect fail missing-file

if (( failures > 0 )); then
  echo "$failures test(s) failed"
  exit 1
fi
echo "All tests passed"
