# Releasing KAB

## Android: the upload key

Google Play needs every release signed with the same key, forever: if the key is lost,
new versions can't be published as updates. Only the project owner creates and keeps it.
Never put the key or its passwords in Git, a chat or an email.

1. Make a folder **outside the project**, for example `~/kab-keys`, and create the key there
   (it asks for a password and your name; choose a strong password and save it in a
   password manager):

   ```bash
   mkdir -p ~/kab-keys && keytool -genkey -v -keystore ~/kab-keys/kab-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Create `app/android/key.properties` (already ignored by Git) with:

   ```
   storeFile=/Users/<you>/kab-keys/kab-upload.jks
   storePassword=<the password>
   keyAlias=upload
   keyPassword=<the password>
   ```

3. Back up `kab-upload.jks` and the password somewhere safe outside this Mac.
4. Build the file for Google Play:

   ```bash
   cd app && flutter build appbundle --release
   ```

   The result is `app/build/app/outputs/bundle/release/app-release.aab`.

In Play Console, choose **Play App Signing** (Google keeps the final signing key; this
upload key can then be replaced if it is ever lost).

Without `key.properties`, release builds use the debug key: they run on a test phone,
but Google Play refuses them.

## iPhone

Signing on iPhone is done by Xcode with the Apple Developer account (99 USD a year),
needed for TestFlight and the App Store.

## Before each release

- Raise `version:` in `app/pubspec.yaml` (for example `1.0.1+2`: the number after `+`
  must go up every time).
- `flutter analyze`, `flutter test` and `supabase test db` all pass.
