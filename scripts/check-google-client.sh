#!/usr/bin/env bash
# Stop if an app's Info.plist has no real Google OAuth client.
# Same rule as OAuthConfig.isConfigured: both values set, no placeholder from Secrets.example.xcconfig.
#
# Usage: scripts/check-google-client.sh <path/to/Info.plist>
set -euo pipefail

PLIST="${1:?Usage: check-google-client.sh <Info.plist>}"
if [[ ! -f "$PLIST" ]]; then
  echo "error: $PLIST does not exist" >&2
  exit 1
fi

read_key() {
  /usr/libexec/PlistBuddy -c "Print :$1" "$PLIST" 2>/dev/null || echo ""
}

CLIENT_ID="$(read_key GoogleClientID)"
CLIENT_SECRET="$(read_key GoogleClientSecret)"

if [[ -z "$CLIENT_ID" || "$CLIENT_ID" == *1234567890-abcdefg* ]]; then
  echo "error: GoogleClientID in $PLIST is empty or a placeholder" >&2
  exit 1
fi
if [[ -z "$CLIENT_SECRET" || "$CLIENT_SECRET" == *replace-me* ]]; then
  echo "error: GoogleClientSecret in $PLIST is empty or a placeholder" >&2
  exit 1
fi
echo "Google client: $CLIENT_ID"
