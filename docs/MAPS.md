# Google Maps key

The app shows Google Maps when a driver chooses the pickup and destination of a ride. Maps need an **API key** from Google. The key is **never committed to Git**: each person puts it in two local files.

## 1. Get a key (once, in your browser)

1. Open <https://console.cloud.google.com> and sign in.
2. Create a project, for example **KAB**.
3. **Billing**: Google asks for a billing account (a card) before maps work. Showing maps inside a phone app is currently free; check Google's pricing page for the latest.
4. **APIs & Services → Library**: turn on **Maps SDK for Android** and **Maps SDK for iOS**.
5. **APIs & Services → Credentials → Create credentials → API key**.
6. **Restrict the key** (important — a maps key is inside every installed app, so anyone could copy it; restrictions stop them using it):
   - *API restrictions*: only **Maps SDK for Android** and **Maps SDK for iOS**.
   - *Application restrictions*: Android apps with package `rw.kab.kab` (plus your debug SHA-1 fingerprint), and iOS apps with bundle ID `rw.kab.kab`. Google allows one kind of application restriction per key, so you may make **two keys**: one for Android, one for iPhone.

## 2. Put the key in the project (on your computer)

**Android** — add this line to `app/android/local.properties` (the file already exists and is not in Git):

```
MAPS_API_KEY=your-android-key
```

**iPhone** — copy the example file and put your key in it:

```bash
cp app/ios/Flutter/Secrets.example.xcconfig app/ios/Flutter/Secrets.xcconfig
```

then edit `Secrets.xcconfig` so it reads `MAPS_API_KEY = your-ios-key`. (`Secrets.xcconfig` is not in Git.)

Rebuild the app after adding a key (`flutter run`, or ▶ in Xcode). Hot reload is not enough.

## Without a key

The app still builds and runs; the map screen is just blank (grey), and the log says the key is missing.

## How it is wired (for developers)

- Android: `android/app/build.gradle.kts` reads `MAPS_API_KEY` from `local.properties` into the manifest (`com.google.android.geo.API_KEY`).
- iPhone: `ios/Flutter/Debug.xcconfig` and `Release.xcconfig` include `Secrets.xcconfig` if it exists; `Info.plist` has `GMSApiKey = $(MAPS_API_KEY)`; `AppDelegate.swift` passes it to the Maps SDK.
