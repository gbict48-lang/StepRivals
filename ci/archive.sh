#!/usr/bin/env bash
# Archives the app for devices with an ad-hoc signature ("-").
# The signature embeds the entitlements (HealthKit, Game Center, App Group) without needing a
# development certificate or registered device on the CI runner. The export step then re-signs
# everything with the cloud-managed App Store distribution certificate.
# usage: ci/archive.sh <archivePath> <buildNumber> <teamID or "">
set -euo pipefail
ARCHIVE="$1"; BUILD="$2"; TEAM="${3:-}"
bash "$(dirname "$0")/xcb.sh" -project StepRivals.xcodeproj -scheme StepRivals \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  CURRENT_PROJECT_VERSION="$BUILD" \
  ${TEAM:+DEVELOPMENT_TEAM="$TEAM"} \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="-" AD_HOC_CODE_SIGNING_ALLOWED=YES \
  PROVISIONING_PROFILE_SPECIFIER="" PROVISIONING_PROFILE="" \
  archive
