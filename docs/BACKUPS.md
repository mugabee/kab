# Backups

Supabase's free plan has no backups, so one Mac saves KAB's online data every day.

## What is saved

One encrypted file a day, `kab-YEAR-MONTH-DAY.tar.gz.enc`, with:

- every row of the online database, sign-in accounts included;
- the uploaded files (profile photos and driver documents);
- the project's code from GitHub, whose migrations rebuild the tables.

It is kept for 30 days in two places: `~/.kab-backup/backups` and iCloud Drive, in "KAB backups".

**Not saved:** the settings made in dashboards and the secret keys (Supabase sign-in settings, SMTP,
Edge Function secrets, the two Vault secrets for notifications). Keep the keys in a password manager.

## Set it up on a Mac

Docker must be running and `supabase login` and `supabase link` done.

```bash
bash backup/install.sh
```

It asks for a backup password once and keeps it in the Mac's keychain. **Save it in a password
manager too: without it no backup can be opened.** Run it again after changing a script in `backup/`.

macOS then checks every hour while the Mac is on, and makes one backup a day. After three failures
in one day it shows a notification.

## Check it

```bash
tail -3 ~/.kab-backup/backup.log
```

Once a month, and before each release, prove that the newest backup can be restored. This needs
`supabase start`, uses a throwaway local database and changes nothing online:

```bash
~/.kab-backup/restore.sh --test
```

Make an extra backup before anything risky:

```bash
~/.kab-backup/backup.sh --now
```

## Bring the data back

To look something up, or to recover a few rows, open a backup into a new folder:

```bash
~/.kab-backup/restore.sh ~/.kab-backup/backups/kab-2026-12-28.tar.gz.enc ~/kab-restored
```

After losing the whole project, restore into a **new, empty** Supabase project, never over a working one:

1. Open the newest backup as above. Unpack `kab/project.tar.gz` if the code is gone as well.
2. Create the project, `supabase link` to it, and run `supabase db push`.
3. The migrations add starting rows that the backup also holds. Empty those tables first
   (`settings`, `blocked_words`), then load `kab/data-to-load.sql` with `psql` in one transaction
   (`--single-transaction -v ON_ERROR_STOP=1`).
4. Upload the files: `supabase storage cp -r --experimental --remote kab/files/avatars ss:///`, and
   the same for `driver-documents`.
5. Compare with `kab/rows.txt`, then deploy the Edge Functions and enter the secrets and sign-in
   settings again. The app needs the new project's address and key (`app/lib/config/env.dart`).

Delete the opened folder afterwards: it holds personal data that is no longer encrypted.

Anyone who deleted their account after the backup was made comes back with it. Delete those accounts again.
