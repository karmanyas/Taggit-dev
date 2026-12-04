# Taggit — Architecture

## 1. Principles

1. **Feature-first, layered inside.** Code is grouped by business feature;
   each feature has `domain / data / presentation` layers. Deleting a feature
   folder removes the feature.
2. **Dependencies point inward.** `presentation → domain ← data`. The domain
   layer has no Flutter, Dio or storage imports.
3. **Errors are values.** Repositories return `Result<T>` (`Ok` / `Err`) and
   never throw. Every transport/platform exception is mapped once, in
   `core/error/exception_mapper.dart`, to a typed `Failure`.
4. **Navigation is declarative.** Screens do not navigate on sign-in/out; the
   router derives the correct location from auth state.
5. **Everything is swappable.** All dependencies are Riverpod providers, so
   tests (and the mock API mode) replace them with fakes via overrides.
6. **Design tokens, not hard-coded styles.** Colours, spacing and radii come
   from `core/theme/app_tokens.dart`, so the design phase changes one file.

## 2. Folder layout

```
lib/
├── main.dart                     # entry point → bootstrap(AppConfig.fromEnvironment())
├── app/
│   ├── app.dart                  # MaterialApp.router, theme, l10n, env banner
│   ├── bootstrap.dart            # composition root: error hooks, async init, overrides
│   └── router/                   # go_router config, route constants, auth + onboarding guard
├── core/                         # cross-cutting, feature-agnostic
│   ├── config/                   # AppConfig + environments (dart-define)
│   ├── di/                       # root providers (config, storage)
│   ├── error/                    # Failure hierarchy, Result, exception mapper
│   ├── extensions/               # BuildContext helpers (theme, l10n, snackbars)
│   ├── location/                 # LocationService (geolocator) + GeoPoint
│   ├── logging/                  # AppLogger (+ crash-reporter hook)
│   ├── network/                  # Dio client (+ token refresh), endpoints, API error codes
│   ├── storage/                  # SecureStore / KeyValueStore abstractions + keys
│   ├── theme/                    # TAGGIT tokens (TaggitColors…), ThemeData, BrandAssets
│   ├── utils/                    # validators, external links (Maps, privacy policy)
│   └── widgets/                  # TaggitLogo, buttons, tag glyphs, async views
├── features/
│   ├── auth/                     # reference vertical slice — copy this shape
│   │   ├── auth_providers.dart   # DI wiring for the feature (only place that picks impls)
│   │   ├── domain/
│   │   │   ├── entities/         # User, AuthState (pure Dart, freezed)
│   │   │   └── repositories/     # AuthRepository (abstract contract)
│   │   ├── data/
│   │   │   ├── datasources/      # remote (HTTP + Fake), local (secure storage)
│   │   │   ├── models/           # DTOs with JSON (freezed + json_serializable)
│   │   │   └── repositories/     # AuthRepositoryImpl → Result<T>
│   │   └── presentation/
│   │       ├── controllers/      # AuthController: requestOtp / verifyOtp / signOut
│   │       ├── pages/            # LoginPage (email step + "Check your email" code step)
│   │       └── widgets/          # LoginHeroBackground
│   ├── permissions/              # PermissionService (permission_handler) + onboarding flag
│   ├── alerts/                   # out-of-range alerts: BackgroundMonitor (platform
│   │                             # channel), OutOfRangeAlertsController, Settings switch
│   ├── devices/                  # the tracker itself
│   │   ├── domain/               # TaggitDevice, TagIdentity, QrPayloadParser,
│   │   │                         # Proximity (RSSI→distance), TagMatcher, DeviceRepository
│   │   ├── data/                 # local cache + remote (HTTP/Fake), BleScanner
│   │   │                         # (UniversalBleScanner / SimulatedBleScanner)
│   │   └── presentation/         # DevicesController, ProximityController, DeviceMonitor,
│   │                             # MyTaggitsPage, AddTaggitPage (scanner), DeviceCard
│   ├── settings/                 # account screen (sign out, permissions, privacy)
│   └── splash/
└── l10n/
    ├── app_en.arb                # source strings (add app_<lang>.arb for languages)
    └── gen/                      # generated — do not edit
test/                             # mirrors lib/; helpers/ has the app harness + FakeApi (HTTP)
config/                           # env.dev / env.staging / env.prod (.json)
docs/api/openapi.yaml             # backend contract (see docs/API.md)
backend/                          # the API: Node.js + TypeScript + Fastify + PostgreSQL
                                  # (see backend/README.md)
android/app/src/main/kotlin/com/taggit/taggit/monitor/
                                  # background monitor: foreground service, BLE scan,
                                  # out-of-range state machine, notifications
android/app/src/test/kotlin/      # JVM unit tests for that (gradlew :app:testDebugUnitTest)
.run/                             # shared Android Studio run configurations
```

## 3. Data flow

```
Widget ──watch──► Controller (Notifier/AsyncNotifier) ──► Repository (interface)
                                                              │
                                    RepositoryImpl ◄──────────┘
                                     │          │
                         RemoteDataSource   LocalDataSource
                         (Dio / Fake)       (SecureStore / KeyValueStore)
```

- Data sources may throw. The repository wraps each call in `runGuarded`,
  which converts any error into `Err(Failure)`.
- Controllers expose state; widgets render it (use `AsyncValueView` for the
  loading / error / data triad).
- Mapping DTO → entity happens in the data layer (`toDomain()`), so backend
  contract changes never leak into UI code.

## 4. Key mechanisms

### Configuration & environments
`AppConfig.fromEnvironment()` reads compile-time `--dart-define`s.
`USE_MOCK_API=true` swaps every remote data source for its `Fake…`
implementation, so UI work proceeds before the backend exists. Non-prod builds
show an environment ribbon.

### Authentication & routing
- Passwordless against **our own API** (contract: `docs/api/openapi.yaml`,
  rules: `docs/API.md`): `requestOtp(email)` emails a 6-digit code,
  `verifyOtp(email, code)` returns access + refresh tokens and the user.
  `AuthController` (`AsyncNotifier<AuthState>`) restores the session at start
  and exposes both plus `signOut` (which revokes the refresh token).
- `appRouterProvider` listens to auth state **and** the permissions onboarding
  flag; `authGuard()` (pure, unit-tested) drives splash → login →
  permissions (first run) → My TAGGITs, preserving deep links via `?from=` and
  rejecting open-redirect targets.
- HTTP 401 → `AuthInterceptor` (a `QueuedInterceptor`) refreshes once via
  `POST /auth/token/refresh` (rotating refresh token) and replays the request;
  parallel 401s share that refresh. Only a *rejected* refresh fires
  `SessionEvents.onSessionExpired` → controller clears the local session →
  router shows login with an "expired" notice. An unreachable server keeps
  the user signed in. (No dependency cycle between HTTP and auth.)
- API errors are RFC 9457 Problem Details; `exception_mapper.dart` keeps
  their `code` on the `Failure`, and screens word known codes themselves
  (`ApiErrorCodes`, `DeviceErrors`).

### Permissions
- `PermissionsPage` explains Bluetooth, Location, Camera, Notifications and
  requests them in that OS-dialog order (location, camera, nearby devices,
  notifications). Denials don't block; My TAGGITs shows a banner with the fix.
- Android declares `BLUETOOTH_SCAN` **without** `neverForLocation` (that flag
  filters beacon-style advertisements). iOS usage strings in `Info.plist` also
  switch on the matching `permission_handler` code under Swift Package Manager.
- The price of that: Android hides Bluetooth tags from an app without
  **precise** location. "Approximate" is as bad as no location, so
  `AppPermission.location` only counts as granted when precise, and My TAGGITs
  shows a banner for either case (`locationAccessProvider`, re-checked on
  resume). Its button asks again, which on Android 12+ offers the "use precise
  location" upgrade, and opens app settings if Android no longer shows the
  dialog. iOS needs no location for Bluetooth, so no banner there.

### Devices & Bluetooth proximity
```
QR code ──QrPayloadParser──► TagIdentity ──register──► DeviceRepository ──► local cache + API
                                                              │
BleScanner.sightings ──TagMatcher──► ProximityController (RSSI smoothing → metres, seenAt)
        ▲                                   │
   DeviceMonitor ◄── devices + BT state     └──► DeviceCard: Nearby / Not detected, distance, last seen
   (scans only while My TAGGITs is visible and the app is in the foreground;
    every 30 s per tag persists lastSeen + phone location → "Show last location" in Google Maps)
```
- **The hardware** is a MOKO BeaconX Pro (model M1-PNDA, firmware
  BXP-D-M1_V1.1.0), read from a real tag on 2026-12-04. It advertises about
  once a second from a random static address, connectable, with service data
  `0xFEAB` (MOKO info frame `0x40`: calibrated RSSI, interval, battery mV and
  its own MAC) and the name "BeaconX Pro" in the scan response. Its GATT
  services: Battery (0x180F), Device Information (0x180A), MOKO's
  password-protected setup service (`e62a0001-…`), the Eddystone
  configuration service (`a3c87500-…`) and Nordic DFU. No Immediate Alert
  service, so the app can't make it beep.
- Watching is by listening; connecting is brief. `TagLink` finds a tag by
  radio (`TagMatcher`, through the `SharedScan` the proximity monitor also
  uses) and connects only to read battery and model (`TagConnector`, standard
  services only), then disconnects: a connected beacon stops advertising. It
  runs when a TAGGIT is added (`showConnectTaggitSheet`, with "Add anyway")
  and from a card's *Device info*; results are kept per tag (`TagInfoStore`).
- iPhones hide MAC addresses; `TagMatcher` also finds the tag's MAC inside its
  service data (and manufacturer data), so iOS needs no firmware change.
- **Distance** (`ProximityController`): Android scans in low-latency mode in
  the foreground (about one reading per broadcast; the default low-power mode
  caught ~1 in 10). `RssiFilter` takes the median of the last 6 s (drops
  spikes from hands, pockets, reflections) with light smoothing. The RSSI
  expected at 1 m is this phone's calibration (*Calibrate distance*: 15 s at
  exactly 1 m, median, stored per tag on the phone), else the tag's own
  figure (`TagBroadcast`: MOKO 0x40 frame, Eddystone or iBeacon), else
  −59 dBm. Shown to 0.1 m below 10 m, whole metres beyond: an RSSI estimate,
  typically within about ±0.5 m up close and ±1–2 m at 5–10 m.
- `BleScanner` has a real (`universal_ble`) and a simulated implementation
  (`USE_SIMULATED_BLE=true`, for emulators).
- The API is the source of truth for *which* TAGGITs a user has:
  `DevicesController` shows the cache instantly, then `syncDevices()` replaces
  it with `GET /devices` (keeping the newer last-seen of the two). Cache
  writes are serialised so a slow sync can't erase a fresh registration.
- Each persisted sighting is also sent to `PUT /devices/{id}/last-seen`
  (best effort, logged on failure).

### Out-of-range alerts (background)
```
OutOfRangeAlertsController ──MethodChannel──► TagMonitorService (Android foreground service)
  (signed in + switch on +                      BLE scan filtered by tag address
   permissions + TAGGITs)                       RangeTracker: heard → silent 1 min → alert once
        ▲                                       MonitorStore: config + newest sighting per tag
        └── app resumes: takeSightings() ◄──────┘  (+ phone location) until the app takes them
            → recordSighting() → cache + PUT /devices/{id}/last-seen
```
- Dart decides *what* to watch; the native service does the watching, so it
  keeps going with the app swiped away. The Dart side sends the tag list and
  every notification string already localised, and the service stores them so
  it needs no Flutter engine.
- A tag is armed by its first sighting (a TAGGIT left at home doesn't alert at
  every start), alerts once after `OutOfRangeAlertsController.alertAfter`
  (1 min) of silence, and the alert clears when it's heard again. Bluetooth off
  pauses the clock. An inexact `AlarmManager` alarm at the next deadline wakes
  the phone, so an alert can come up to about a minute late, but there are no
  periodic wake-ups.
- Service types `connectedDevice|location`. Location is not optional: our scan
  permission doesn't disclaim location, so Android only delivers background
  scan results to an app that may use location. A location-type service can
  only start while the app is on screen. After a reboot or an update the
  service can't start itself, so it posts "Out-of-range alerts are paused —
  open TAGGIT" instead. No background-location permission is needed.
- Required: Nearby devices, precise location, notifications. The switch is on
  Settings → *Out-of-range alerts* (default on); missing permissions show there.
- `USE_SIMULATED_BLE=true` also simulates the background monitor: the first
  TAGGIT goes quiet 40 s into every 3 minutes, so its alert can be seen on an
  emulator.
- iOS: `UnsupportedBackgroundMonitor` for now (see section 7).

### Storage
- Secrets (tokens, cached user) → `SecureStore` (Keychain / Android Keystore).
- Registered TAGGITs → `KeyValueStore` as JSON, keyed per user
  (`devices.<userId>`): an offline cache of `GET /devices`. In mock mode the
  fake API keeps its own copy under `mock_server.devices.<userId>`.
- Non-sensitive settings → `KeyValueStore` (preloaded at bootstrap; synchronous reads).
- The Android background monitor has its own preferences file
  (`taggit_background_monitor`): its config and pending sightings. Turning
  alerts off or signing out clears it.
- Every key lives in `core/storage/storage_keys.dart`.
- Android `allowBackup=false` so encrypted data is never restored onto a
  device that lacks the matching Keystore key.

### Errors & logging
- `Failure` subclasses: `NetworkFailure`, `ServerFailure`,
  `UnauthorizedFailure`, `ValidationFailure` (with field errors),
  `StorageFailure`, `UnexpectedFailure`. Messages are user-safe.
- Uncaught Flutter and platform errors are routed to `AppLogger.error`.
  Set `AppLogger.errorReporter` in `bootstrap.dart` to plug in
  Crashlytics/Sentry.

## 5. Adding a feature (checklist)

1. `lib/features/<name>/domain/` — entities (freezed) + repository interface.
2. `data/` — DTOs (`fromJson`), remote data source (+ `Fake…` for mock mode),
   local data source if needed, `…RepositoryImpl` using `runGuarded`.
3. `<name>_providers.dart` — wire data sources and repository.
4. `presentation/` — controller (`Notifier`/`AsyncNotifier`) + pages/widgets.
5. Add routes to `AppRoutes` + `app_router.dart`.
6. Add strings to `lib/l10n/app_en.arb`.
7. `dart run build_runner build`, then tests under `test/features/<name>/`.

## 6. Conventions

- Imports: always `package:taggit/...` (enforced by lint).
- Material imports come from `package:material_ui/material_ui.dart`
  (Flutter 3.47+ deprecates `package:flutter/material.dart`).
- No hard-coded user-facing strings: use `context.l10n`.
- No hard-coded colours/spacing: use `context.colors`, `AppSpacing`, `AppRadius`.
- Widgets keyed for tests use `Key('<screen>.<element>')`.
- Generated files (`*.g.dart`, `*.freezed.dart`, `lib/l10n/gen`) are committed;
  CI fails if they are stale.

## 7. Decisions deferred to the design / backend phase

| Topic | Current state | Decide when |
|---|---|---|
| Email-code backend | **Live:** `backend/` (Node.js + TypeScript + PostgreSQL) on AWS Lightsail in account 856716755239, ap-south-1: `https://taggit.1x0f8pnm9r9ny.ap-south-1.cs.amazonlightsail.com/v1`, used by `env.staging.json` and `env.prod.json`. Codes go out through Gmail SMTP | add a custom domain (e.g. `api.taggit.com`) before store release, so the address can't change under shipped apps; split staging from production when real users arrive |
| In-app account deletion | `DELETE /me` in the contract; no button yet | before App Store submission (guideline 5.1.1(v)) |
| QR code content of production tags | **Known:** `MAC:E1:FB:F8:CA:8F:82,NAME:Taggit Bag`; the parser also accepts plain MAC / JSON / URL forms | — |
| Distance accuracy | RSSI at 1 m from: this phone's *Calibrate distance* > the tag's announced figure (−65 dBm) > −59 dBm; path-loss exponent 2.0 | if far distances read short/long in real homes, tune `Proximity.pathLossExponent` (2.0 open space, 2.5–3 indoors) or add a second calibration point |
| Official logo, login hero photo, app icon | code-drawn stand-ins (`BrandAssets` = null), default Flutter launcher icon | as soon as the files are available |
| Privacy policy URL | placeholder `PRIVACY_POLICY_URL` | before release |
| Out-of-range alerts on iOS | Android only; iOS shows "Not available on this phone yet" | iOS only lets an app scan in the background for a **service UUID**, so the firmware must advertise one (or accept connections, so iOS reports the disconnect). Needs the hardware team's answer, then a Mac to build and test |
| Play Console foreground-service declaration | manifest declares `connectedDevice` + `location` | before the first Play release: App content → Foreground services, with a short video of the alert |
| Out-of-range delay | 1 minute (`OutOfRangeAlertsController.alertAfter`) | tune with real tags; could become a per-TAGGIT setting |
| Embedded map for last location | opens Google Maps app/web | if an in-app map is wanted (needs a Maps API key) |
| Application / bundle ID | `com.taggit.taggit` | before first store upload (permanent) |
| Native flavors (separate app IDs/icons per env) | env via dart-define only | when a Mac is available for Xcode schemes |
| Crash reporting / analytics | hook only | vendor choice |
