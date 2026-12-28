#!/bin/bash
# Sends the iPhone app's symbol files (dSYM) to Firebase. Without them Crashlytics receives
# iPhone crashes but can't show them. Run it after each "flutter build ipa --release":
#   bash ios/upload_symbols.sh            the archive that was just built
#   bash ios/upload_symbols.sh FOLDER     another folder with dSYM files
set -euo pipefail
folder="${1:+$(cd "$1" && pwd)}"
cd "$(dirname "$0")/.."
folder="${folder:-build/ios/archive/Runner.xcarchive/dSYMs}"
tool=build/ios/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/upload-symbols
app_id=$(sed -nE "s/.*firebaseIosAppId = '([^']+)'.*/\1/p" lib/config/env.dart)
[ -n "$app_id" ] || { echo "firebaseIosAppId is empty in lib/config/env.dart"; exit 1; }
[ -d "$folder" ] || { echo "No symbol files in $folder: build the iPhone app first."; exit 1; }
[ -x "$tool" ] || { echo "Firebase's upload tool is missing: build the iPhone app first."; exit 1; }
"$tool" -ai "$app_id" -p ios -- "$folder"
