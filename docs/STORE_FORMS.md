# Answers for the store forms

Prepared from what the app does (28 December 2026). Check them again before each submission:
they must stay true, and the privacy policy must say the same.

## Links

| Field | Value |
|---|---|
| Website | https://kabshare.com |
| Privacy policy | https://kabshare.com/privacy.html |
| Terms of use | https://kabshare.com/terms.html |
| Account deletion (Google) | https://kabshare.com/delete-account.html |
| Support email | support@kabshare.com |

## Data collected (Google "Data safety", Apple "App Privacy")

All of it except crash reports is linked to the person's account. None is used for tracking or advertising, and
none is sold. It is encrypted in transit, and people can ask for deletion.

| Data | Why | Required? |
|---|---|---|
| First name | Account, shown to other users | Yes |
| Email address, phone number | Sign-in, contact by the KAB team | Yes |
| Photo | Profile | Optional |
| Gender | Women-only rides, never shown | Optional |
| Precise location | Showing the map; the car's position during a trip; SOS | Optional (riders), during trips (drivers) |
| Messages in the app | Group chat of a ride | Optional |
| Photos of ID, licence and car papers | Checking drivers | Drivers only |
| Payment accounts (MoMo number, bank account) | So riders can pay the driver directly | Drivers only |
| Searches, rides and amounts | Matching rides, sharing the cost | Yes |
| Notification token of the phone | Phone notifications | Optional |
| Crash reports: error, app version, phone model, a random installation id | Finding and fixing problems. **Not linked** to the person | Optional (Profile switch) |

Processed for KAB by: Supabase (database, sign-in, files), Google (maps, place search,
notifications, crash reports with Firebase Crashlytics), Apple (iPhone notifications), Resend (email codes), Africa's Talking (SMS codes).

Not used: contacts, background location, advertising ID, analytics.

## User content (chat)

- Terms with rules on what is not allowed; accepted by using the app.
- A word filter refuses messages with offensive words (`blocked_words`).
- Report a person, and block a person (chat > People in this ride; their page).
- Admins get an alert for each report and can suspend an account.

## Payments

Riders pay drivers directly, outside the app, for a physical service (a seat in a car). The
app sells nothing digital, so in-app purchase does not apply. During the free beta nothing
is paid.

## Age

Accounts are for people aged 18 or over.

## Sign-in for the reviewers

Reviewers can't receive KAB's codes. Shortly before submitting:

1. In the Supabase dashboard (Authentication > Sign In / Providers > Phone), add a **test phone
   number** with a fixed code and an end date after the review.
2. Sign in with it once, give it a name, and check that it can search and join a ride.
3. Post a few rides for the coming days with a test driver, so the reviewer finds something.
4. Write the number and the code in the review notes (App Store Connect; Play Console > App access).
   Never in this repository.
5. After the review, remove the test number and the test rides.
