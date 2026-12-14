# Contributing to KAB

Thanks for helping build KAB. This project is owned by **Mugabe Richard**. The repository is public to read, but collaborators are added by invitation.

## Before you start

1. Ask the project owner for access to the GitHub repository.
2. Read the [Project Guide](docs/PROJECT_GUIDE.md): it lists the scope, decisions and coding rules.
3. Follow **Getting started** in the [README](README.md) to run the database and the app.
4. Add yourself to the **Team** table in the README in your first pull request.

## How to make a change

1. Pick or agree on one small task with the project owner.
2. Create a branch from `main`, for example `feature/driver-signup` or `fix/fare-rounding`.
3. Make the change, run the checks below, and commit with a clear message.
4. Open a pull request into `main`. Explain what changed and why, in plain words, and how you tested it (emulator, simulator or phone).
5. The project owner reviews and merges. Do not push directly to `main`.

## Checks before a pull request

```bash
supabase test db            # database tests must all pass
cd app && flutter analyze   # no errors
cd app && flutter test      # app tests must pass
```

Test the feature on Android, and on iPhone if it touches anything platform-specific.

## Rules that matter most

- Never commit secrets (API keys, `.env` files, keystores) or real user data — **this repository is public**. The Supabase **service role key** never goes in the app.
- Money is whole Rwandan francs (integers) and is always calculated on the server.
- Database changes go in a **new** migration file in `supabase/migrations/`; never edit an applied one.
- New tables need row-level security with explicit policies, listed in the pull request.
- Ask the project owner before adding a dependency or deleting files.
- Every text users see goes in **both** `app/lib/l10n/app_en.arb` and `app_rw.arb` (Kinyarwanda is the default); never write fixed English text in a screen. See [docs/TRANSLATIONS.md](docs/TRANSLATIONS.md).

## Reporting a problem

Open a GitHub issue with what you did, what you expected, what happened, and the device you used.
