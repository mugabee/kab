# Working on the iPhone app in Xcode

The iPhone app lives in `app/ios/`. Flutter builds the Dart code; Xcode builds, signs and runs the iPhone app around it. Use Xcode for iPhone-only work (permissions in `Info.plist`, signing, app icon, push setup) and to run on a real iPhone. For everyday coding, `flutter run` is faster because it has hot reload.

## First time

1. Get the Flutter parts ready (creates `ios/Flutter/Generated.xcconfig`, which is not in Git):

   ```bash
   cd app
   flutter pub get
   ```

2. Open the **workspace**, not the project:

   ```bash
   open app/ios/Runner.xcworkspace
   ```

   (`Runner.xcodeproj` alone does not include the Flutter packages.)

3. Make sure the local Supabase is running (`supabase start`), so the app can reach the server.

## Run on the simulator

1. At the top of Xcode, choose the scheme **Runner** and a simulator (for example *iPhone 18 Pro*).
2. Press **▶ Run** (⌘R).

The first build takes a few minutes; later ones are quicker. If you changed Dart code or `pubspec.yaml`, run `flutter pub get` (or `flutter build ios --simulator --debug`) once before pressing Run in Xcode.

## Run on your own iPhone (free Apple ID)

1. Xcode → **Settings → Accounts → +** → *Apple ID*, and sign in with your own Apple ID.
2. In the left panel click **Runner** (blue icon) → target **Runner** → **Signing & Capabilities**:
   - tick **Automatically manage signing**;
   - **Team**: choose *Your Name (Personal Team)*.
   - If Xcode says the bundle identifier is taken, change `rw.kab.kab` to something unique such as `rw.kab.kab.yourname` (only on your machine; don't commit that change).
3. Connect the iPhone with a cable, unlock it and tap **Trust**.
4. On the iPhone: **Settings → Privacy & Security → Developer Mode → On** (it restarts).
5. In Xcode choose your iPhone as the destination and press **▶ Run**.
6. The first time, the iPhone blocks the app: **Settings → General → VPN & Device Management** → your Apple ID → **Trust**.

Notes:

- With a free Apple ID the app stops opening after **7 days**; run it again from Xcode to renew.
- A real iPhone can't use `127.0.0.1` to reach Supabase on your Mac. Point the app at your Mac's address on the same Wi-Fi network (see `app/lib/config/env.dart`, which is local only; `env.example.dart` shows the format), or at the online Supabase project.
- TestFlight, the App Store and push notifications need the paid Apple Developer Program ($99/year); see `docs/PROJECT_GUIDE.md`.

## Don't commit

- `ios/Flutter/Generated.xcconfig`, `ios/Flutter/ephemeral/` (already ignored).
- Your personal Team ID or a changed bundle identifier. If Xcode adds `DEVELOPMENT_TEAM` to `project.pbxproj`, leave that change out of your commit.
