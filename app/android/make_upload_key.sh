#!/bin/bash
# Creates KAB's Android upload key and tells the project where it is.
# The password is typed by you, hidden, and is saved only in key.properties (never in Git).
set -euo pipefail
umask 077
project="${KAB_PROJECT:-$(cd "$(dirname "$0")/../.." && pwd)}"
key="${KAB_KEY:-$HOME/.kab-keys/kab-upload.jks}"
mkdir -p "$(dirname "$key")"
props="$project/app/android/key.properties"
keytool="/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"
for f in "$key" "$props"; do
  if [ -e "$f" ]; then echo "Stopped: $f already exists. Nothing was changed."; exit 1; fi
done
echo "Choose a password of at least 12 characters. Four words joined with dashes work well."
echo "You will not see it while typing. That is normal."
while true; do
  read -rsp "Password: " p1; echo
  # key.properties is a Java properties file: backslashes and accents would be changed in it.
  if [ "${#p1}" -lt 12 ]; then echo "Too short: ${#p1} characters, at least 12 are needed. Try again."; continue; fi
  if ! [[ "$p1" =~ ^[A-Za-z0-9._@#%+=\!-]+$ ]]; then echo "Only letters, numbers and . _ - @ # % + = ! are possible (no spaces). Try again."; continue; fi
  read -rsp "Same password again: " p2; echo
  [ "$p1" = "$p2" ] && break
  echo "They are different. Try again."
done
export KAB_PW="$p1"
"$keytool" -genkeypair -keystore "$key" -storetype PKCS12 -storepass:env KAB_PW -keypass:env KAB_PW \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload -dname "CN=KAB, O=KAB, C=RW" 2>/dev/null \
  || { echo "The key could not be created."; exit 1; }
printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=upload\nkeyPassword=%s\n' "$key" "$p1" "$p1" > "$props"
echo "Done. The key is $key"
