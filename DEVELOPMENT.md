# Nafas — developer guide

Nafas is a quit-smoking app by Yassine Chaabane, for Android, built with Flutter (Dart). Code, comments and commit
messages are in English.

Nafas 1.0 was a web app (HTML/CSS/JS) in an Android WebView, in `app/`. The Flutter app (1.1 and later) has all of
its features, and its rules, texts, number formats and crypto are tested against what the web app's own code gives.
`app/` stays as that reference; it is not built any more.

## Where things are

```
lib/main.dart, lib/app.dart        the start: on a phone that had Nafas 1.0 its data moves first, then the pages
lib/core/                          the logic, no widgets: core.dart (time since quitting, money, health, milestones,
                                   badges), model.dart (what is saved), community.dart (the community's rules),
                                   quiz.dart, rig.dart (the exercise figure), formats.dart, currency_names.dart
lib/data/                          the phone's storage: local_store.dart (keys and texts, in one file),
                                   app_store.dart ('nafas.v1'), photo_store.dart (face photos),
                                   migration.dart (the move from Nafas 1.0)
lib/i18n/                          the texts in 10 languages; how a duration is written
lib/ui/                            the pages and their parts: router.dart (every page), shell.dart (tabs, Back),
                                   theme.dart (colours, fonts), welcome.dart (intro, onboarding), today.dart, …
lib/ui/community/                  the community's pages: feed, post, stories, create, explore, profile, activity,
                                   messages, doctors (+ moderation), the account card
lib/community/                     the community's engine: backend.dart (the one door to Firebase, with
                                   firebase.dart under it), community.dart (its state and writes), crypto.dart,
                                   vault.dart, pictures.dart (pictures to upload), blob_image.dart (to show)
assets/                            fonts/ (with their licences), i18n/<lang>.json, img/, money/names.json,
                                   migrate/export.js (runs in the old app's WebView during the move)
android/                           the Android app: id com.nafas.app, signing, backup rules
test/                              the tests (tools/test.sh); test/fixtures/ holds what the web app's code gave
test_screens/                      the pages drawn as on a phone, into test_screens/out/*.png
integration_test/                  the community on a phone against the Firebase emulators, next to the web app
tools/                             test.sh, check_apk.sh, gen_*.cjs (the fixtures, from the web app's code),
                                   check_dart_crypto.cjs, firebase-test/, and the web app's own checks
firebase/                          Firestore and Storage security rules (firebase.json for the CLI and emulators)
signing/nafas.keystore             the app's key
app/                               Nafas 1.0, the WebView app (the reference; see the end of this guide)
.github/workflows/build-apk.yml        every push to main: tests, Nafas.apk and Nafas.aab, release v1.1.<run>
.github/workflows/flutter-preview.yml  every push to flutter: tests, a preview APK, pre-release
```

## Rules

- **10 languages**: every text a person sees is a key in all ten `assets/i18n/<lang>.json`: en, fr, aeb (Tunisian
  Derja, Arabic letters), aeb-latn (Derja, Latin letters), ar, es, de, it, pt, tr (`test/i18n_test.dart` checks
  that every language has every text). Arabic and Derja in Arabic letters read right to left: lay out with start
  and end, never left and right.
- **Saved data**: the profile and what happened since quitting are saved under `nafas.v1` in the web app's exact
  JSON (`lib/core/model.dart`). Never break old saved data, and read every saved value defensively (it may be old,
  empty or damaged). The same goes for `nafas.vault.<uid>` (the community account's key on the phone) and the
  other `nafas.*` keys.
- **The key**: every Nafas, 1.0 included, is signed with `signing/nafas.keystore` (alias `nafas`, password
  `nafas-app`, set in `android/app/build.gradle.kts`). **Never change or delete it**: Android refuses an update
  signed with another key, and uninstalling erases the phone's data. The key is in this public repository, so it
  proves nothing about who built an APK: get Nafas only from this repository's Releases.
- **Other people's words are text**: what comes from the db or from other people is shown as plain text, never as
  markup or a link, and pictures come only from the project's Storage.
- Face photos stay on the phone: never uploaded, and left out of Android's cloud backup.

## The app

- **Pages**: five tabs (Today, Health, Community, Activity, Me) and their sub-pages, all listed in
  `lib/ui/router.dart`. The phone's Back button closes what is open first, then goes back through the pages you
  went through; on Today it leaves the app (`lib/ui/shell.dart`).
- **Look**: cobalt `#1846d1` band, sky `#9fe4ff` on it, white cards on `#f4f7fd`, coral only for the craving button
  and slips; light and dark, following the phone (`lib/ui/theme.dart`). Fonts Sora (numbers, titles) and Figtree
  (text), with Noto Kufi Arabic and IBM Plex Sans Arabic for Arabic letters, bundled in `assets/fonts/` (SIL Open
  Font License), so the app looks the same without internet.
- **Storage** (`lib/data/local_store.dart`): every key in one file, `nafas_storage.json`, written to a `.tmp` file
  first and then renamed over the old one, so a crash never leaves half a file. Face photos are files in `photos/`.
- **The move from Nafas 1.0** (`lib/data/migration.dart`): on the first start, a hidden WebView opens the old app's
  address (`https://appassets.androidplatform.net`), where its localStorage and IndexedDB are, and
  `assets/migrate/export.js` sends all of it over; then the pages show. The WebView's data is never deleted. A move
  that fails says "Your progress is still here", with Try again and Start without it. A phone that never had the
  old app starts with the intro. A community account's sign-in can't move: people sign in once more.

## Community backend: Firebase

The community (posts, stories, profiles, follows, end-to-end encrypted messages, pictures) runs on **Firebase**
(Auth with email and password, Firestore, Storage). The project is named in `lib/community/firebase_config.dart`;
those values are not secrets, `firebase/*.rules` protect the data. The community's code calls only
`lib/community/backend.dart`, never Firebase: Firebase sits under its three small interfaces (`RawDb`, `AuthApi`,
`BlobApi`; `lib/community/firebase.dart`), so the tests run on fakes.

- **States** (`ComState`): `idle` (not started), `off` (no backend), `signin` (the account card on the feed),
  `loading`, `ready`, `error`.
- **Private data** (`data/users/<uid>/…`, i.e. the messages' private key): encrypted on the phone with a random
  vault key (AES-GCM bound to the path). The vault key is in `vault/<uid>`, locked with PBKDF2(password, 600k);
  the phone keeps it as `nafas.vault.<uid>`. So the Firebase project's owner can't read messages. Signed in but no
  vault key on the phone → signed out (sign in again). Password reset → a new vault and a new messages key; older
  messages show "can't be read". The crypto is byte for byte the web app's WebCrypto (`lib/community/crypto.dart`).
- **Owner (moderator)**: has a doc `owners/<uid>`, made by hand in the Firebase console.
- **Pictures**: id `<uid>_<name>`, stored at `u/<uid>/<name>`, shown from
  `https://firebasestorage.googleapis.com/v0/b/<bucket>/o/u%2F<uid>%2F<name>?alt=media` (public read, writes only
  in your own folder) and kept on the phone once downloaded. One over 2048 px on a side opens smaller; one over
  4096 × 4096 px is not opened.
- **Rules**: `firebase/firestore.rules`, `firebase/storage.rules` — each person writes only their own docs, shapes
  and sizes checked, banned people (`mod/state.banned`) can't write, private data only encrypted.

Community data model (one public doc per person, written only by that person):
- `feed/<uid>`: `{nick, last, bio, av (asset id), since (quit date, if shown), posts[{id, at, text, img, mood, day}], replies[{id, to: 'uid:postId', at, text}], hearts['uid:id'], stories[{id, at, text, img, bg}], follow[{u, at}]}`
- `dm/<uid>`: `{pub (JWK P-256), out[{id, to, at, iv, ct}]}` — messages that person sent, encrypted
- `mod/state`: `{hidden[], banned[], doctors{uid: {name, spec}}}` (owner only); `apply/<uid>`, `reports/<uid>`
- `vault/<uid>`, `owners/<uid>`; images in Storage

### Firebase setup (once, in the console)
1. Create a project; add a **Web app**; copy its config into `lib/community/firebase_config.dart` (Nafas 1.0 reads
   it from `app/src/main/assets/www/js/app/firebase-config.js`).
2. Authentication → Sign-in method → **Email/Password** on.
3. Firestore Database → create (production mode) → Rules: paste `firebase/firestore.rules` → Publish.
4. (Photos) Upgrade to Blaze → Storage → Get started → Rules: paste `firebase/storage.rules` → Publish; put the bucket
   name (`<project>.firebasestorage.app`) in `storageBucket`.
5. Owner: sign up in the app, copy your User UID (Authentication → Users), Firestore → collection `owners` → document
   with that UID as its ID (any field, e.g. `at`).

## How to check your work

Flutter 3.50.3, and Java 21 for the Android build. Before you push:
1. `flutter analyze` → "No issues found!"
2. `tools/test.sh` (every test, in the Europe/Paris time zone the fixtures were made in) → "All tests passed!"
3. Screens: `TZ=Europe/Paris flutter test test_screens` draws the pages into `test_screens/out/`. Look at them, and
   compare them with the last run's.
4. Crypto against WebCrypto: `tools/test.sh test/crypto_test.dart && node tools/check_dart_crypto.cjs`.
5. The community against the Firebase emulators: `tools/firebase-test/README.md` (the rules, the web app's
   two-person test, and `cross.cjs`: the web app and the Flutter app on an Android emulator, each reading what the
   other wrote).
6. On a phone: `flutter build apk --release --target-platform android-arm,android-arm64`, then
   `tools/check_apk.sh build/app/outputs/flutter-apk/app-release.apk com.nafas.app Nafas`: the key, the package,
   the name, native code for ARM only and compressed. A fourth argument checks the versionCode; it checks an
   `.aab` too.

## Releases and previews

- **Release**: every push to `main` runs "Build APK" (`.github/workflows/build-apk.yml`): the tests, then `Nafas.apk`
  (for phones) and `Nafas.aab` (for the Play Store), each checked by `tools/check_apk.sh`, published as the latest
  release `v1.1.<run>`, with the run number as the versionCode. Phones get it from
  https://github.com/yassine1158/nafas-android/releases/latest. Run by hand on another branch, it builds and checks
  everything and publishes nothing.
- **Preview**: every push to `flutter` runs "Flutter preview": the tests, then `NafasFlutterPreview.apk`, published as
  the pre-release `flutter-preview-<run>`. It installs next to Nafas (`com.nafas.app.preview`, "Nafas Flutter") and
  never touches Nafas's data. `[skip ci]` in a commit message skips it.

## Nafas 1.0: the web app (`app/`)

Nafas 1.0.x was `app/src/main/java/com/nafas/app/MainActivity.kt` (a WebView serving
`https://appassets.androidplatform.net/assets/www/index.html`) and the web app in `app/src/main/assets/www` (classic
scripts, no build step). It is the reference the Flutter app was checked against: `tools/gen_*.cjs` run its code in
Node to make `test/fixtures/`, `tools/firebase-test/` runs it in Chromium, and `assets/migrate/export.js` reads what
it saved. Keep it as it is. Its own guide is this file as of 1.0.8 (`git show ff2699d:DEVELOPMENT.md`), its checks
`node tools/check_labels.js`, `python3 tools/test_pages.py en`, `node tools/test_nav.cjs` and
`node tools/audit_layout.cjs`, its build `gradle assembleDebug` (Gradle 8.9, Java 17).

## Ideas for later
- phone notifications (a daily reminder of the promise, milestones)
- a backup of the progress (profile and events) in the community account, to move to a new phone
- the Play Store: `Nafas.aab` is ready. The store signs the app with the key it is given (Play App Signing): with
  this key, the store's Nafas and the APKs from Releases update each other; with a new, private key they can't.
- iPhone: Flutter builds the same app for iOS (`flutter create --platforms ios .`, then a Mac with Xcode and
  Firebase's iOS settings)
