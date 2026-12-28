#!/bin/bash
# Opens a KAB backup. docs/BACKUPS.md explains how to bring the data back online.
#   restore.sh FILE FOLDER   opens FILE into a new FOLDER
#   restore.sh --test        loads the newest backup into a throwaway local database and counts
#                            every table; needs "supabase start". Nothing online is touched.
set -euo pipefail
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
home="${KAB_BACKUP_HOME:-$HOME/.kab-backup}"
KEYCHAIN_NAME="KAB backup"
[ -f "$home/config" ] && . "$home/config"

# gunzip stops if the file is damaged; tar alone would not notice.
open_backup() { # file, folder
  mkdir "$2"
  if password=$(security find-generic-password -a kab -s "$KEYCHAIN_NAME" -w 2>/dev/null); then
    openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -pass fd:3 -in "$1" 3<<< "$password" | gunzip | tar -xf - -C "$2"
  else # another Mac: openssl asks for the password
    openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -in "$1" | gunzip | tar -xf - -C "$2"
  fi
  # The file records are left out: uploading the files again creates them.
  awk '/^COPY "storage"\./{skip=1} !skip{print} /^\\\.$/{skip=0}' "$2/kab/data.sql" > "$2/kab/data-to-load.sql"
}

if [ "${1:-}" != "--test" ]; then
  [ $# -eq 2 ] || { sed -n '2,6p' "$0"; exit 1; }
  open_backup "$1" "$2"
  echo "Opened in $2/kab"
  exit 0
fi

file=$(find "$home/backups" -name 'kab-????-??-??.tar.gz.enc' | sort | tail -1)
[ -n "$file" ] || { echo "No backup found."; exit 1; }
work=$(mktemp -d "$home/work.XXXXXX")
db="${KAB_TEST_DB:-supabase_db_kab}"
copy=kab_restore_test
sql() { docker exec -i "$db" psql -U supabase_admin -v ON_ERROR_STOP=1 -q "$@"; }
trap 'rm -rf "$work"; sql -d postgres -c "drop database if exists $copy" > /dev/null 2>&1' EXIT
echo "Testing $(basename "$file")"
open_backup "$file" "$work/open"
sql -d postgres -c "drop database if exists $copy" -c "create database $copy" 2> /dev/null
# The same tables as the project's, without the scheduled jobs (they may live in one database only).
docker exec "$db" pg_dump -U supabase_admin -s --exclude-extension=pg_cron -N cron postgres \
  | docker exec -i "$db" psql -U supabase_admin -q -d "$copy" > "$work/tables.log" 2>&1
sql -d "$copy" --single-transaction < "$work/open/kab/data-to-load.sql" > /dev/null
wrong=0; tables=0; rows=0
while read -r table count; do
  case $table in storage.*) continue;; esac
  found=$(sql -d "$copy" -At -c "select count(*) from $table" < /dev/null)
  tables=$((tables+1)); rows=$((rows+found))
  [ "$found" = "$count" ] || { echo "DIFFERENT $table: $count saved, $found restored"; wrong=1; }
done < "$work/open/kab/rows.txt"
saved=$(awk '/^storage.objects /{print $2}' "$work/open/kab/rows.txt")
files=$(find "$work/open/kab/files" -type f | wc -l | tr -d ' ')
[ "$files" -ge "${saved:-0}" ] || { echo "DIFFERENT files: $saved saved, $files found"; wrong=1; }
[ $wrong -eq 0 ] || exit 1
echo "OK: $tables tables, $rows rows and $files files match."
