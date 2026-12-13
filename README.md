# Mero Sahara app

Customer, parent and assistant experiences in one Flutter codebase.
Backend: [mero-sahara-backend](https://github.com/aashishg07/mero-sahara-backend) · Staff dashboard: [mero-sahara-frontend](https://github.com/aashishg07/mero-sahara-frontend)

## Setup

1. **Firebase (push notifications).** `android/app/google-services.json` is not in this repo.
   Download it from the Firebase console → *Project settings* → *Your apps* → the Android app
   (`np.com.merosahara.mero_sahara_app`) and put it at `android/app/google-services.json`.
2. Run against your local backend (USB/wireless device with `adb reverse tcp:8000 tcp:8000`):

       flutter pub get
       flutter run --dart-define=API_BASE=http://localhost:8000   # default is https://merosahara.duckdns.org

3. Production build:

       flutter build apk --release --dart-define=API_BASE=https://merosahara.duckdns.org

Optional: `--dart-define=EMERGENCY_NUMBER=100`.

## Layout
- `lib/src/core` API client (refresh-once on 401, `ApiError`, `Paged`), session facade, push (`push.dart`)
- `lib/src/repos`, `lib/src/models` repositories and tolerant JSON wrappers
- `lib/src/ui` theme (palette in `theme.dart`), shared widgets, map/location picker
- `lib/features/{auth,customer,parent,assistant,common}` screens
  - assistant: verification, open job board (`open_jobs.dart`), my jobs, earnings
  - customer: requests with price offers, parents, family
  - common: task detail, live trip tracking (`trip_tracking.dart`), alerts

API contract: `docs/FRONTEND_INTEGRATION.md` in the backend repo.

## Trying it on iOS without a Mac

`.github/workflows/ios-simulator.yml` builds an iOS **simulator** app on GitHub's Macs.

1. Once: add the repository secret `API_BASE` (Settings → Secrets and variables → Actions)
   with the backend address, e.g. `https://<name>.trycloudflare.com`.
2. Actions → **iOS simulator build** → **Run workflow** (about 10–15 min).
3. Download the `MeroSahara-ios-simulator` artifact, unzip it once to get
   `MeroSahara-ios-simulator.zip`, and upload that zip at <https://appetize.io> as an iOS app.
   Appetize gives a link that runs the app in the browser.

Push notifications are off on iOS for now (no `GoogleService-Info.plist`, no APNs key).
Real iPhones need TestFlight and a paid Apple Developer account.

## Not done yet
- Invitation deep links, ARB strings (UI is English; Nepali switches locale only)
- Invoice/receipt PDF download, member permission editor
- Live trip location is sent only while the app is in the foreground
- Map tiles use OpenStreetMap's public servers — switch to a provider before launch
