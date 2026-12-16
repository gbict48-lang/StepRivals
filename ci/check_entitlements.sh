#!/usr/bin/env bash
# Fails when the app or widget is missing an entitlement it needs.
set -euo pipefail
APP="$1"
check() { # <bundle> <key>...
  local bundle="$1"; shift
  local ent; ent=$(codesign -d --entitlements :- "$bundle" 2>/dev/null || true)
  for key in "$@"; do
    if ! grep -q "$key" <<<"$ent"; then echo "::error::$(basename "$bundle") is missing entitlement $key"; echo "$ent"; exit 1; fi
  done
  echo "✓ $(basename "$bundle"): $*"
}
check "$APP" com.apple.developer.healthkit com.apple.developer.game-center com.apple.security.application-groups
check "$APP/PlugIns/StepRivalsWidget.appex" com.apple.security.application-groups
