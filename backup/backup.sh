#!/bin/bash
# Saves KAB's online data in one encrypted file a day. docs/BACKUPS.md explains it.
# macOS runs it every hour; it does nothing once today's backup exists.
# "backup.sh --now" makes a new one at once.
set -euo pipefail
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
home="${KAB_BACKUP_HOME:-$HOME/.kab-backup}"
# config sets TARGET, SOURCE_URL, CLOUD_DIR, KEEP_DAYS and KEYCHAIN_NAME
. "$home/config"
today=$(date +%F)
name="kab-$today.tar.gz.enc"
[ "${1:-}" != "--now" ] && [ -f "$home/backups/$name" ] && exit 0

# Only one backup at a time: two exports at once cancel each other's login.
if [ -f "$home/running" ] && kill -0 "$(cat "$home/running")" 2>/dev/null; then exit 0; fi
echo $$ > "$home/running"
work=$(mktemp -d "$home/work.XXXXXX")

say() { echo "$(date '+%F %T') $*" >> "$home/backup.log"; }
finish() {
  code=$?
  rm -rf "$work" "$home/running"
  if [ $code -ne 0 ]; then
    say "FAILED while: $step"
    echo x >> "$home/failed-$today"
    # A short loss of internet is normal, so only the third failure of a day is announced.
    if [ "$(wc -l < "$home/failed-$today")" -eq 3 ]; then
      osascript -e "display notification \"Failed while: $step. Is Docker running and the internet on?\" with title \"KAB backup\"" || true
    fi
  fi
}
trap finish EXIT
# Stops a command that hangs, for example when the internet drops.
limit() { perl -e 'alarm shift; exec @ARGV or die' "$@"; }
password() { security find-generic-password -a kab -s "$KEYCHAIN_NAME" -w; }

step="reading the backup password"
password > /dev/null

step="exporting the database"
cd "$work"
mkdir kab
# shellcheck disable=SC2086  # TARGET is one or two plain words
limit 900 supabase db dump $TARGET --data-only --use-copy -f "$work/kab/data.sql" < /dev/null > export.log 2>&1
grep -q '^COPY "auth"\."users"' kab/data.sql
grep -q '^COPY "public"\."profiles"' kab/data.sql
grep -q '^RESET ALL;' kab/data.sql   # the last line of a complete export
# Rows per table, so a restore can be checked.
awk '/^COPY /{t=$2; gsub(/"/,"",t); n=0; on=1; next} /^\\\.$/{if(on) print t, n; on=0; next} on{n++}' kab/data.sql > kab/rows.txt

step="copying the uploaded files"
mkdir kab/files
for bucket in avatars driver-documents; do
  expected=$(awk -F'\t' -v b="$bucket" '/^COPY "storage"\."objects"/{on=1; next} /^\\\.$/{on=0} on && $2==b{n++} END{print n+0}' kab/data.sql)
  [ "$expected" -eq 0 ] && continue
  limit 1800 supabase storage cp -r -j 4 --experimental $TARGET "ss:///$bucket" "$work/kab/files/" < /dev/null >> export.log 2>&1
  copied=$(find "kab/files/$bucket" -type f | wc -l)
  [ "$copied" -ge "$expected" ]
done

step="copying the project's code"
# Holds the migrations, which rebuild the tables the data goes into.
limit 300 curl -fsSL "$SOURCE_URL" -o kab/project.tar.gz
tar -tzf kab/project.tar.gz | grep 'supabase/migrations/.*\.sql' > /dev/null

step="encrypting"
tar -cf - kab | gzip | openssl enc -aes-256-cbc -pbkdf2 -iter 600000 -salt -pass fd:3 -out "$name" 3< <(password)
# Open it again before trusting it. gunzip checks every byte; tar alone would not.
openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -pass fd:3 -in "$name" 3< <(password) | gunzip | tar -tf - > list.txt
grep -q '^kab/data.sql$' list.txt

step="saving"
mkdir -p "$home/backups"
mv "$name" "$home/backups/$name"
step="copying to iCloud Drive"
mkdir -p "$CLOUD_DIR"
cp -p "$home/backups/$name" "$CLOUD_DIR/$name"

step="removing old backups"
for folder in "$home/backups" "$CLOUD_DIR"; do
  find "$folder" -maxdepth 1 -name 'kab-????-??-??.tar.gz.enc' -mtime "+$KEEP_DAYS" -delete
done
find "$home" -maxdepth 1 -name 'failed-*' -delete
say "OK $name $(du -h "$home/backups/$name" | cut -f1 | tr -d ' ')"
