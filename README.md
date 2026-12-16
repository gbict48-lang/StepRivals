# StepRivals

Step counter game for iPhone: race your friends (Game Center), keep your streak, earn XP and badges, open the daily mystery chest and walk famous routes (Everest, Camino, Route 66…) with your real steps.

- SwiftUI · iOS 17 · HealthKit + Core Motion · Game Center leaderboards & achievements · WidgetKit · StoreKit 2
- 13 languages (`tools/validate_l10n.py` checks them)
- Project generated with XcodeGen (`project.yml`)

## CI
`.github/workflows/testflight.yml` builds every push and uploads to TestFlight when these repository secrets exist:
`APPLE_TEAM_ID`, `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY` (contents of the .p8 file).

`screenshots.yml` (manual) renders App Store screenshots in every iPhone size; `pages.yml` publishes `site/` (privacy, terms, support) to GitHub Pages.

## App Store Connect setup
See `docs/APP_STORE.md`.

Fonts: Space Grotesk and DM Sans (SIL Open Font License, see `StepRivals/Resources/Fonts`).
