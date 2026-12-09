# Jarz Kitchen

- `jarz_kitchen/` - the Flutter app (Android first, arm64).
- `backend/` - Supabase backend and self-host files.
- `seed_tools/` - scripts that build the seed data.
- `research/`, `ARCHITECTURE.md` - design notes.

## CI: build and distribute

`.github/workflows/android.yml` ("Android build + Firebase") runs on every push to `main` that touches
`jarz_kitchen/**`, and manually from the Actions tab (optional `release_notes` input). It runs
`flutter analyze`, `flutter test`, builds a signed arm64 release APK (build number = run number),
uploads it as a workflow artifact (30 days) and sends it to testers with Firebase App Distribution.
If `FIREBASE_SERVICE_ACCOUNT_JSON` is empty, distribution is skipped with a notice and the APK is still
available as an artifact. Without the keystore secrets the APK is debug-signed and a warning is shown.
No builds are run locally.

## GitHub settings (Settings > Secrets and variables > Actions)

Secrets:
- `ANDROID_KEYSTORE_BASE64` - upload keystore (.jks) encoded with base64 (`base64 -w0 upload-keystore.jks`).
- `ANDROID_KEYSTORE_PASSWORD` - keystore password.
- `ANDROID_KEY_ALIAS` - key alias inside the keystore.
- `ANDROID_KEY_PASSWORD` - key password.
- `SUPABASE_ANON_KEY` - Supabase anon (public) key, compiled into the app.
- `FIREBASE_SERVICE_ACCOUNT_JSON` - full JSON of a Google service account with the "Firebase App Distribution Admin" role.

Variables:
- `SUPABASE_URL` - Supabase project URL.
- `FIREBASE_ANDROID_APP_ID` - Firebase Android app id (`1:123456789:android:abc...`).
- `FIREBASE_TESTERS` - comma-separated tester emails, e.g. `a@x.com,b@y.com`.

## Add a tester

Add the email to the `FIREBASE_TESTERS` variable (comma-separated). The next distributed build emails them
an invite to install via the Firebase App Tester / link. Testers can also be added in the Firebase console
under App Distribution > Testers & Groups.

## Signing key

Never commit `*.jks`, `key.properties` or service-account JSON (all git-ignored). Keep the same keystore
forever: Android only updates an app signed with the same key.
