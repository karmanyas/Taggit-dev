# TAGGIT

TAGGIT tracker app for **Android** and **iOS**, built with Flutter. Users sign in
with an emailed code, grant permissions, scan the QR code on a TAGGIT device to
register it, and see each tag's Bluetooth proximity and last-seen time/location.

**Flow:** email → 6-digit code → permissions → My TAGGITs → Add TAGGIT (scan QR) →
name it → live Nearby / Not detected, distance, last seen.

| | |
|---|---|
| Flutter / Dart | 3.50.1 (stable) / 3.14 |
| State & DI | Riverpod 3 |
| Navigation | go_router 18 |
| Networking | Dio 5 |
| Models | Freezed 4 + json_serializable |
| Bluetooth LE | universal_ble 3 (BSD-3) |
| QR / barcode | mobile_scanner 7 |
| Location | geolocator 14 (Google Play services fused location on Android) |
| Permissions | permission_handler 13 |
| Storage | flutter_secure_storage 11 (secrets), shared_preferences (settings, device cache) |
| Android | AGP 9.3, Gradle 9.5, Kotlin 2.4, minSdk 24, compileSdk 37 |
| iOS | Deployment target 15.0, Swift Package Manager |

> **Why not flutter_blue_plus?** Since v2 it requires a paid commercial license
> for for-profit companies and sends a build-time "license ping" with your app
> name. `universal_ble` is BSD-3 with no telemetry.

See **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)** for the architecture,
folder layout and conventions, and **[docs/API.md](docs/API.md)** for the
backend contract (OpenAPI: [docs/api/openapi.yaml](docs/api/openapi.yaml)).

---

## 1. Machine setup (Windows)

Installed on the original dev machine:

- Flutter SDK at `D:\flutter` (stable channel)
- Android SDK at `%LOCALAPPDATA%\Android\Sdk` with cmdline-tools, NDK 28.2, CMake 3.22.1
- Pub package cache at `D:\pub-cache` (keeps packages on the same drive as the project)

Run once in a **normal PowerShell window** (not from an automation tool) so the
settings land in your real user profile:

```powershell
[Environment]::SetEnvironmentVariable('PUB_CACHE', 'D:\pub-cache', 'User')
[Environment]::SetEnvironmentVariable('ANDROID_HOME', "$env:LOCALAPPDATA\Android\Sdk", 'User')
$p = [Environment]::GetEnvironmentVariable('Path', 'User'); foreach ($d in 'D:\flutter\bin', "$env:LOCALAPPDATA\Android\Sdk\platform-tools", 'D:\pub-cache\bin') { if (($p -split ';') -notcontains $d) { $p += ";$d" } }; [Environment]::SetEnvironmentVariable('Path', $p, 'User')
```

Then open a new terminal and run:

```powershell
flutter config --android-studio-dir "D:\Android Studio"
flutter --disable-analytics
flutter doctor
```

Restart Android Studio afterwards so it picks up the new variables.

New machine? `git clone -b stable https://github.com/flutter/flutter.git D:\flutter`,
then the steps above, then `flutter doctor --android-licenses`.

### Android Studio

1. **Settings → Plugins → Marketplace → "Flutter"** → Install (pulls in Dart) → restart.
2. **File → Open** → this folder.
3. If prompted, set **Settings → Languages & Frameworks → Flutter → SDK path** to `D:\flutter`.
4. In the **device** dropdown (laptop icon) pick an Android emulator or phone, not "Windows".
5. Pick a run configuration: `Taggit dev`, `Taggit dev (simulated BLE)`, `Taggit local API`, `Taggit staging`,
   `Taggit prod`, `All tests`.
   - Real phone → `Taggit dev` (real Bluetooth + camera).
   - Emulator → `Taggit dev (simulated BLE)`: emulators have no Bluetooth radio,
     so sightings are simulated (every 3rd tag stays "Not detected").

### iOS

iOS apps can only be **built and signed on macOS with Xcode**. On Windows you
can write all the Dart code; for iOS you need one of:

- a Mac (`flutter run` on a simulator/device, then archive in Xcode), or
- CI on a macOS runner. `.github/workflows/ci.yml` already compiles iOS
  (`--no-codesign`) on every push.

---

## 2. Daily commands

```powershell
flutter pub get                      # install packages (+ generates l10n)
flutter run                          # dev env, mock API (no args needed)
flutter run --dart-define-from-file=config/env.staging.json
dart run build_runner watch          # regenerate freezed/json code on save
flutter analyze                      # must be clean
flutter test                         # unit + widget tests
```

Release builds:

```powershell
flutter build appbundle --release --dart-define-from-file=config/env.prod.json
flutter build ipa --release --dart-define-from-file=config/env.prod.json   # macOS only
```

Android release signing: copy `android/key.properties.example` to
`android/key.properties` and fill it in (never commit it). Without it, release
builds are signed with the debug key.

---

## 3. Environments

| File | `APP_ENV` | API | Notes |
|---|---|---|---|
| `config/env.dev.json` | dev | **mock** (in-app fakes) | default when no args are passed |
| `config/env.staging.json` | staging | our API | |
| `config/env.prod.json` | prod | our API | network logs off, no env banner |
| `config/env.local.json` | dev | `backend/` on your PC | run configuration **Taggit local API** |

`API_BASE_URL` includes the API version (`…/v1`). The hosts are placeholders
(`*.invalid`) until the backend is deployed; see [docs/API.md](docs/API.md) for
pointing the app at a server, including one on your PC.
These files are compiled into the app: **never put secrets in them.**

**Mock mode login:** any email, then any 6-digit code. `000000` simulates a
wrong code. The mock API keeps each user's TAGGITs on the device and rejects
duplicates the way the real API does.

**Adding a TAGGIT without a camera** (emulator): on the scan screen tap *Enter
code manually* and type the device address, e.g. `E1:FB:F8:CA:8F:82`.

### QR code formats accepted

The device's Bluetooth address is its identity. TAGGITs carry
`MAC:E1:FB:F8:CA:8F:82,NAME:Taggit Bag`; these work too:
`DC:0D:30:32:71:50`, `DC0D30327150`, `TAGGIT:DC0D30327150`,
`{"mac":"DC0D30327150","name":"Backpack"}`, `https://…?mac=DC0D30327150&name=Backpack`.
See `lib/features/devices/domain/qr_payload_parser.dart`.

### Bluetooth matching (important for iOS)

Android reports the tag's MAC address, so a sighting matches the QR code
directly. **iOS hides MAC addresses**; TAGGIT hardware (MOKO BeaconX Pro) already
broadcasts its MAC in its service data, which the app matches on iPhones.
When a TAGGIT is added the app connects for a moment to read its battery and
model; *Device info* on a TAGGIT's menu does the same later.

**Distance:** for the best accuracy, use *Calibrate distance* on a TAGGIT's
menu once per phone: hold the tag exactly 1 m away while it measures. Without
it the app uses the calibration the tag announces.
Distance uses RSSI with a 1 m reference of −59 dBm (`Proximity` in
`lib/features/devices/domain/proximity.dart`); calibrate it with real hardware.

**Android needs precise location** to show the app any Bluetooth tag; with
"approximate" it hides them all. My TAGGITs shows a banner with a *Turn on*
button that brings up Android's "change to precise location" dialog. To test
it: `adb shell pm revoke com.taggit.taggit android.permission.ACCESS_FINE_LOCATION`.

### Out-of-range alerts

With the app in the background or closed, Android keeps watching your TAGGITs
and alerts when one hasn't been heard for a minute ("Keys is out of range",
with *Show last location*). A "Watching N TAGGITs" notification stays up while
it runs. It needs Nearby devices, precise location and notifications, and can
be switched off in Settings. Details: docs/ARCHITECTURE.md, *Out-of-range
alerts*.

- **Try it on the emulator:** run `Taggit dev (simulated BLE)`, add a TAGGIT,
  press Home. The first TAGGIT goes quiet after 40 s, its alert appears about
  1–2 minutes later, and clears when it's "heard" again at 3 minutes.
- **Some phones (Xiaomi, Huawei, some Samsung modes) stop background apps.**
  If alerts stop, set TAGGIT's battery usage to *Unrestricted*.
- **iOS:** not yet, it needs a firmware change (see ARCHITECTURE section 7).
- Native unit tests: `cd android; .\gradlew.bat :app:testDebugUnitTest`.

---

## 4. Troubleshooting

**Gradle: `java.io.IOException: Unable to establish loopback connection`**
(cause: `UnixDomainSockets.connect0 ... Invalid argument`). The JDK could not
create its internal AF_UNIX socket in `%LOCALAPPDATA%\Temp`. This was observed
on the setup machine for processes started by automation tooling, not in
Android Studio itself. If it happens to you, point the JDK at another folder:

```powershell
New-Item -ItemType Directory -Force D:\tmp
$env:JAVA_TOOL_OPTIONS = "-Djdk.net.unixdomain.tmpdir=D:\tmp"
flutter build apk --debug
```
