# Running the Pump Warranty app

Step-by-step instructions for running this Flutter app on **Web**, **Android** and **iOS**.

The app is a UI ported from the Claude Design project
`Pump Warranty App.dc.html`.

**Always run and build with `--dart-define-from-file=.env`.** Every command in
this doc — on every platform — includes that flag, and you should too. Without
it the app silently falls back to `InMemoryPumpRepository`, an in-memory
stand-in over seeded data with its own fake, non-persistent sign-in. It's real
repository code and useful for hermetic tests, but it is *not* the live app: no
Supabase session survives a restart in that mode, and nothing you do there
touches the real database. Set up `.env` once (below) and pass the flag every
time so you're always driving the real backend.

Every screen now reads from the database. There is no mock-data file left:
dashboards, transfers, the distributor and dealer directories, the returns
queue, sales lists, notifications, serial tracing and the reports chart all go
through `PumpRepository`. The writes (record a sale, send a transfer, confirm a
delivery, swap a unit under warranty, escalate, accept/reject) enforce the same
rules the database does — a pump cannot be sold twice, a range you do not hold
cannot be transferred, only Admin resolves an escalation.

### One-time: point the app at Supabase
1. See [`supabase/README.md`](supabase/README.md) to set up your database schema.
2. Copy `.env.example` to `.env` and fill in your Supabase credentials.
3. Pass `--dart-define-from-file=.env` on every `flutter run` / `flutter build`
   from here on — every command below already includes it.

*(Alternatively, you can pass individual variables on the command line using
`--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...` if
you prefer that to the env file).*

---

## 0. Prerequisites

| Tool | Needed for | Verified version on this machine |
|---|---|---|
| Flutter SDK | everything | 3.44.8 (stable) |
| Dart | everything | 3.12.2 (bundled with Flutter) |
| Chrome | web | 150.x |
| Android Studio + SDK | Android | SDK 36.0.0 |
| Xcode | iOS | 26.4 |
| CocoaPods | iOS | 1.16.2 |

Check your setup at any time:

```bash
flutter doctor
```

Every category that matters for the platform you want to run must show `[✓]`.

---

## 1. One-time setup (all platforms)

From the project root (`/Users/harvi/Documents/Workspace/PumpDistributor`):

```bash
# 1. Fetch Dart package dependencies (google_fonts, cupertino_icons)
flutter pub get

# 2. Confirm the project analyses cleanly
flutter analyze

# 3. Run the test suite (41 tests: renders every screen at 412x892)
flutter test
```

Expected: `No issues found!` and `All tests passed!`

`flutter test` is the one command in this doc that deliberately runs *without*
`--dart-define-from-file=.env` — the suite is written against the in-memory
backend so it stays hermetic and doesn't touch a real database.

### See which devices Flutter can target

```bash
flutter devices
```

Example output:

```
sdk gphone64 arm64 (mobile) • emulator-5554 • android-arm64  • Android 16 (API 36) (emulator)
macOS (desktop)             • macos         • darwin-arm64   • macOS 26.5.2
Chrome (web)                • chrome        • web-javascript • Google Chrome 150.x
```

The middle column is the **device id** you pass to `-d`.

---

## 2. Web

### Run in debug (hot reload)

```bash
flutter run -d chrome --dart-define-from-file=.env
```

Chrome opens automatically with the app. Press `r` in the terminal for hot reload,
`R` for hot restart, `q` to quit.

To pin the port (useful if you want a stable URL):

```bash
flutter run -d chrome --web-port=8080 --dart-define-from-file=.env
# then open http://localhost:8080
```

To run without Flutter launching a browser for you (open the URL yourself):

```bash
flutter run -d web-server --web-port=8080 --dart-define-from-file=.env
```

### Build a production bundle

```bash
flutter build web --no-tree-shake-icons --dart-define-from-file=.env
```

Output lands in `build/web/`. Serve it over HTTP — opening `index.html` directly
via `file://` will **not** work:

```bash
cd build/web
python3 -m http.server 8000
# open http://localhost:8000
```

> **Why `--no-tree-shake-icons`?** The app draws its icons from the Material
> icon font, and some are selected dynamically. Tree-shaking can strip those and
> leave blank squares. Keep the flag for reliable icon rendering.

### Note on window size

`lib/main.dart` wraps the app in `_PhoneFrame`, which caps the layout at
`maxWidth: 460`, so on a wide desktop browser you'll see the phone-shaped app
centred on a grey background. That is intentional — the design reference is an
Android phone at **412 × 892**.

---

## 3. Android

### 3a. Android toolchain notes

`flutter doctor` currently reports two Android warnings on this machine:

```
[!] Android toolchain - develop for Android devices (Android SDK version 36.0.0)
    ✗ cmdline-tools component is missing.
    ✗ Android license status unknown.
```

**These do not block building.** `flutter build apk --debug` was run against this
project and succeeded — Gradle downloaded and auto-accepted the NDK licence on the
way through. So you can skip straight to §3b if you just want to run the app.

Clearing the warnings anyway (recommended, and needed for some CI setups):

1. Open **Android Studio → Settings → Languages & Frameworks → Android SDK →
   SDK Tools**, tick **Android SDK Command-line Tools (latest)**, click Apply.
2. Accept the SDK licences — press `y` at each prompt:

   ```bash
   flutter doctor --android-licenses
   ```

3. Re-check with `flutter doctor`.

> ⏱️ **The first Android build is slow.** It took **~7 minutes** here because
> Gradle had to download the Android NDK (~28.2). Later builds are far quicker.

### 3b. Start a device

Either plug in a physical phone with **USB debugging** enabled, or start an emulator:

```bash
# list available emulators
flutter emulators

# start one by id
flutter emulators --launch <emulator_id>
```

Confirm it is visible:

```bash
flutter devices
```

### 3c. Run

```bash
# if exactly one Android device is attached
flutter run --dart-define-from-file=.env

# or target it explicitly by id
flutter run -d emulator-5554 --dart-define-from-file=.env
```

Hot reload with `r`, hot restart with `R`, quit with `q`.

### 3d. Build installable artifacts

```bash
# Debug APK — installable, no signing needed
flutter build apk --debug --dart-define-from-file=.env
# -> build/app/outputs/flutter-apk/app-debug.apk

# Release APK — needs a signing config (see the warning below)
flutter build apk --release --dart-define-from-file=.env

# Android App Bundle, the Play Store format
flutter build appbundle --release --dart-define-from-file=.env
```

Install a built APK onto a running device:

```bash
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

### Android app identity

- `applicationId`: `com.pumpwarranty.pump_warranty_app` (in `android/app/build.gradle.kts`)
- `minSdk` / `targetSdk`: inherited from the Flutter defaults for 3.44.8
- Display name: `pump_warranty_app` (`android:label` in `AndroidManifest.xml`)

> ⚠️ **Release builds are signed with the debug key.** `android/app/build.gradle.kts`
> still has the generated `signingConfig = signingConfigs.getByName("debug")` in the
> release block. That is fine for local testing but **cannot be published to Play**.
> Add a real keystore + `key.properties` before shipping.

---

## 4. iOS

iOS builds require **macOS with Xcode** — they cannot be produced on Windows or Linux.

### 4a. One-time Xcode setup

```bash
# point the command-line tools at the full Xcode install
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer

# accept the licence
sudo xcodebuild -license accept

# install the platform SDKs Xcode needs
xcodebuild -runFirstLaunch
```

### 4b. Install CocoaPods dependencies

This project has **no `ios/Podfile` yet** — Flutter generates one on the first iOS
build. Run the build once (below) and the file appears, or create it up front:

```bash
cd ios
pod install
cd ..
```

If `pod` is not found, install it:

```bash
sudo gem install cocoapods
# or, with Homebrew:  brew install cocoapods
```

### 4c. Start a simulator

```bash
# list available simulators
xcrun simctl list devices available | grep iPhone

# boot one, then open the Simulator app
xcrun simctl boot "iPhone 15 Pro"
open -a Simulator
```

Or simply `open -a Simulator` and pick a device from **File → Open Simulator**.

### 4d. Run

```bash
# on the booted simulator
flutter run -d "iPhone 15 Pro" --dart-define-from-file=.env

# or let Flutter pick the only attached iOS device
flutter run --dart-define-from-file=.env
```

### 4e. Build

```bash
# Simulator build (no signing required)
flutter build ios --simulator --dart-define-from-file=.env

# Device build, unsigned — useful for CI
flutter build ios --release --no-codesign --dart-define-from-file=.env

# Device build, signed (needs a configured Apple Developer team)
flutter build ios --release --dart-define-from-file=.env

# Distributable archive
flutter build ipa --release --dart-define-from-file=.env
```

### 4f. Running on a physical iPhone

Signing must be configured in Xcode first:

1. `open ios/Runner.xcworkspace` &nbsp;— **open the `.xcworkspace`, not the `.xcodeproj`**
2. Select the **Runner** target → **Signing & Capabilities**
3. Tick **Automatically manage signing** and choose your **Team**
4. Change the **Bundle Identifier** if `com.pumpwarranty.pumpWarrantyApp` is already
   taken on your account
5. Trust the developer certificate on the phone:
   **Settings → General → VPN & Device Management**
6. Back in the terminal: `flutter run -d <your-iphone> --dart-define-from-file=.env`

### iOS app identity

- Bundle identifier: `com.pumpwarranty.pumpWarrantyApp`
- Deployment target: **iOS 13.0**

---

## 5. Useful during development

```bash
flutter run --debug   --dart-define-from-file=.env   # default: hot reload, assertions on
flutter run --profile --dart-define-from-file=.env   # performance profiling build
flutter run --release --dart-define-from-file=.env   # production performance

flutter test                                # all tests — hermetic, no .env needed (see §1)
flutter test test/screen_render_test.dart   # render every screen, catch overflows

flutter clean && flutter pub get    # nuke build artifacts and re-fetch
```

### Navigating the app

On the sign-in screen, tap one of the **demo account** chips at the bottom to
fill credentials, then **Sign in**. These are real seeded accounts in the
Supabase project when you're running with `.env` (and the offline demo login
when you're not):

| Chip | Email | Lands on |
|---|---|---|
| Admin | `admin@pumpco.in` | Admin dashboard |
| Distributor | `distributor@krishnaagri.in` | Distributor dashboard |
| Dealer | `dealer@saipump.in` | Dealer dashboard |

The password for all three is `pump1234`. The role is derived from the email
prefix, and it drives the bottom tab bar and the profile screen.

---

## 6. Troubleshooting

**Fonts look wrong / not like the design**
The app uses `google_fonts`, which **downloads Noto Sans and Roboto Mono over the
network at runtime**. With no connectivity the app silently falls back to the
system font.

This bites specifically on **Android release builds**: the `INTERNET` permission is
declared only in `android/app/src/debug/AndroidManifest.xml` and
`.../profile/AndroidManifest.xml`, **not** in `main/`. A release APK therefore has
no network access and will always render fallback fonts. To fix, add to
`android/app/src/main/AndroidManifest.xml` above `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

The more robust alternative is to bundle the `.ttf` files as assets and drop the
`google_fonts` runtime fetch entirely.

**`flutter run` says "No supported devices connected"**
Run `flutter devices`. If empty, start an emulator/simulator or pass `-d chrome`.

**Signed in, closed the app, and it asked to sign in again**
Almost always means the app was launched without `--dart-define-from-file=.env`
and silently ran on the offline in-memory backend, which never persists a
session — see the callout at the top of this doc. Confirm the flag is on the
command you actually ran.

**Android build fails on licences**
`flutter doctor --android-licenses`, accept everything, then rebuild.

**iOS build fails in CocoaPods**
```bash
cd ios && pod repo update && pod install && cd ..
```

**Stale or bizarre build errors after switching branches/platforms**
```bash
flutter clean
flutter pub get
```

**Web page is blank when opened from the filesystem**
`build/web` must be served over HTTP, not opened via `file://`. See §2.

**Gradle/Xcode caches are huge**
`build/`, `.dart_tool/`, `ios/Pods/` are all regenerable and are gitignored.
Deleting them is always safe.
