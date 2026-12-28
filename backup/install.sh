#!/bin/bash
# Sets up the daily backup on this Mac: bash backup/install.sh
# Run it again after changing the scripts; it keeps the password and the backups.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
home="$HOME/.kab-backup"
job=rw.kab.backup
plist="$HOME/Library/LaunchAgents/$job.plist"
ref=$(cat supabase/.temp/project-ref)
repo=$(git remote get-url origin | sed -E 's#^(https://github.com/|git@github.com:)##; s#\.git$##')

if ! security find-generic-password -a kab -s "KAB backup" > /dev/null 2>&1; then
  echo "Choose a backup password: at least 12 characters, no spaces."
  echo "Example of the style: four words with dashes, like river-table-moto-green (not this one)."
  not_allowed="[^][A-Za-z0-9.,:;!?@#%&*()+=/_\$^~<>{}|-]"
  echo "Save it in your password manager: without it no backup can be opened."
  echo "You will not see it while typing. That is normal."
  while true; do
    read -rsp "Password: " one; echo
    if [ ${#one} -lt 12 ]; then echo "That was ${#one} characters. It needs at least 12."; continue; fi
    if [[ $one =~ $not_allowed ]]; then echo "Please leave out spaces, quotes, backslashes and accented letters."; continue; fi
    read -rsp "Again: " two; echo
    [ "$one" = "$two" ] && break
    echo "They are different. Try again."
  done
  # Sent through a pipe, so the password never shows in the list of running programs.
  printf 'add-generic-password -a kab -s "KAB backup" -w "%s"\n' "$one" | security -i
  security find-generic-password -a kab -s "KAB backup" > /dev/null
fi

mkdir -p "$home/backups" "$HOME/Library/LaunchAgents"
chmod 700 "$home"
cp backup/backup.sh backup/restore.sh "$home/"
chmod 700 "$home/backup.sh" "$home/restore.sh"
cat > "$home/config" <<CONFIG
TARGET="--remote=$ref"
SOURCE_URL="https://codeload.github.com/$repo/tar.gz/refs/heads/main"
CLOUD_DIR="$HOME/Library/Mobile Documents/com~apple~CloudDocs/KAB backups"
KEEP_DAYS=30
KEYCHAIN_NAME="KAB backup"
CONFIG
cat > "$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$job</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$home/backup.sh</string></array>
  <key>StartInterval</key><integer>3600</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardErrorPath</key><string>$home/errors.log</string>
</dict></plist>
PLIST
launchctl bootout "gui/$(id -u)/$job" 2> /dev/null || true
launchctl bootstrap "gui/$(id -u)" "$plist"
echo "Done. The first backup is running now; $home/backup.log shows the result."
