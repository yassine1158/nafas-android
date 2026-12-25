# Nafas — developer guide

Nafas is a quit-smoking app by Yassine Chaabane, for Android, built with Flutter (Dart). Code, comments and commit
messages are in English.

Nafas 1.0 was a web app (HTML/CSS/JS) in an Android WebView, in `app/`. The Flutter app (1.1 and later) has all of
its features, and its rules, texts, number formats and crypto are tested against what the web app's own code gives.
`app/` stays as that reference; it is not built any more.

## Where things are

```
lib/main.dart, lib/app.dart        the start: on a phone that had Nafas 1.0 its data moves first, then the pages
lib/app_info.dart                  the website's addresses (privacy policy, account deletion) and the contact
lib/core/                          the logic, no widgets: core.dart (time since quitting, money, health, milestones,
                                   badges), model.dart (what is saved), community.dart (the community's rules),
                                   quiz.dart, rig.dart (the exercise figure), formats.dart, currency_names.dart
lib/data/                          the phone's storage: local_store.dart (keys and texts, in one file),
                                   app_store.dart ('nafas.v1'), photo_store.dart (face photos),
                                   migration.dart (the move from Nafas 1.0)
lib/i18n/                          the texts in 10 languages; how a duration is written
lib/ui/                            the pages and their parts: router.dart (every page), shell.dart (tabs, Back),
                                   theme.dart (colours, fonts), welcome.dart (intro, onboarding), today.dart,
                                   privacy.dart (the privacy policy and the community rules), …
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
test_store/                        the Play listing's pictures, drawn from the app's pages into build/store/
integration_test/                  the community on a phone against the Firebase emulators, next to the web app
tools/                             test.sh, check_apk.sh, gen_*.cjs (the fixtures, from the web app's code),
                                   check_dart_crypto.cjs, firebase-test/, site/ (the website), and the web
                                   app's own checks
firebase/                          Firestore and Storage security rules (firebase.json for the CLI and emulators)
fastlane/metadata/android/         the Play listing's texts per store language: title, short and full description
store/shots.json                   the store pictures' captions and the feature graphic's tagline, per language
signing/nafas.keystore             the app's key
app/                               Nafas 1.0, the WebView app (the reference; see the end of this guide)
.github/workflows/build-apk.yml        every push to main: tests, then Nafas.aab as release v1.1.<run> (no APK)
.github/workflows/flutter-preview.yml  every push to flutter: tests and a checked preview build, published nowhere
.github/workflows/site.yml             every push to main, and daily: the store pictures and the website, on gh-pages
```

## Rules

- **10 languages**: every text a person sees is a key in all ten `assets/i18n/<lang>.json`: en, fr, aeb (Tunisian
  Derja, Arabic letters), aeb-latn (Derja, Latin letters), ar, es, de, it, pt, tr (`test/i18n_test.dart` checks
  that every language has every text). Arabic and Derja in Arabic letters read right to left: lay out with start
  and end, never left and right.
- **Saved data**: the profile and what happened since quitting are saved under `nafas.v1` in the web app's exact
  JSON (`lib/core/model.dart`). Never break old saved data, and read every saved value defensively (it may be old,
  empty or damaged). The same goes for `nafas.vault.<uid>` (the community account's key on the phone),
  `nafas.blocked` (the people this phone blocked) and the other `nafas.*` keys.
- **The key**: every Nafas, 1.0 included, is signed with `signing/nafas.keystore` (alias `nafas`, password
  `nafas-app`, set in `android/app/build.gradle.kts`). **Never change or delete it**: Android refuses an update
  signed with another key, and uninstalling erases the phone's data. The key is in this public repository, so it
  proves nothing about who built an APK: get Nafas only from this repository's Releases.
- **Other people's words are text**: what comes from the db or from other people is shown as plain text, never as
  markup or a link, and pictures come only from the project's Storage.
- Face photos stay on the phone: never uploaded, and left out of Android's cloud backup.
- **The privacy policy says what the app does**: the `priv.*` texts, shown by `lib/ui/privacy.dart` and by the
  website. When what the community keeps or shows changes, change them in all 10 languages, set `privacyDate` in
  `lib/app_info.dart`, and check the Data safety answers (Google Play, below).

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

## Reminders, widget and shortcuts

- **What and when** (`lib/core/reminders.dart`): `planReminders` plans the next 7 days: the daily promise at the
  chosen time (not on a day it is made), each health step and the goal when it is due; at most 2 a day, and steps and
  the goal never between 22:00 and 08:00: those due from 21:00 wait until 08:00, as Android 12 and later may show a
  notification up to an hour late. Settings are `nafas.reminders` (`{"on", "at", "asked"}`), apart from `nafas.v1`.
  The app asks once, after the first promise (`lib/ui/reminders.dart`).
- **Sync** (`lib/data/outside.dart`): at the start, 300 ms after each change and at each return to the app,
  `OutsideSync` gives the phone the notifications, the widget's card and the icon's shortcuts, in the app's language,
  each only when it changed; one that fails is tried again at the next sync. The phone is `lib/data/phone.dart`:
  `lib/data/android_phone.dart` on Android, `test/support/fake_phone.dart` in the tests.
- **Notifications**: flutter_local_notifications, on one channel, "Reminders". Android 12 and newer show them within
  the hour of their time (the app asks for no exact alarm, and `tools/check_apk.sh` refuses one); 8 to 11 at the
  time, which needs no permission there. Small icon `res/drawable/ic_stat_nafas.xml`, kept from the resource shrinker
  by `res/raw/keep.xml`.
- **Widget** (`android/app/src/main/kotlin/com/nafas/app/NafasWidget.kt`, `res/layout/nafas_widget.xml`): the app
  writes a card (`lib/data/widget_card.dart`) to the SharedPreferences `nafas.widget`, and the widget works out the
  days and the money from it each hour (`WidgetText.kt`), written exactly as the app writes them.
  `test/fixtures/widget_vectors.json` holds cards and amounts with what the app shows for them: the Dart test checks
  it against the app (after a change, `NAFAS_WRITE_VECTORS=1 TZ=Europe/Paris flutter test test/widget_card_test.dart`
  writes it again) and the Kotlin test against the widget: `cd android && ./gradlew :app:testDebugUnitTest` (after
  one `flutter build apk`, which writes `android/local.properties`).
- **Taps from outside**: the widget and the shortcuts send `com.nafas.app.OPEN` with the page (`sos`, `pledge` or
  `home`) to the app's one activity (`MainActivity.kt`, `Launch.kt`), the notifications theirs through the plugin, and
  `lib/ui/opener.dart` opens it. Only a new tap opens a page: from Recents, or brought back after Android ended the
  app, it opens on Today (`Launch.fresh`).
- **On an emulator**, with a release APK (`--target-platform android-x64`): a reminder set 2 minutes ahead shows
  (`adb shell dumpsys notification`), with no exact alarm on Android 12 and newer (`dumpsys alarm`), and its tap opens
  its page; the widget says what Today says, and its button opens SOS with the app open or closed, with one activity
  (`dumpsys activity activities`); the shortcuts (`dumpsys shortcut`); reopened from Recents or after `am kill`, the
  app shows Today.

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
- **Blocking** is kept on the phone (`nafas.blocked`, never sent): a blocked person's posts, replies, cheers,
  stories, profile and messages don't show here, and they aren't told. Unblock in Settings.
- **Reports** (`reports/<uid>`): a post or reply by its id, a story by its key, a person as `<uid>:_person`. Only
  the owner reads them.
- **Deleting an account** (Settings → Delete my account, or the website) needs the password: it signs in again,
  deletes the person's pictures (all of `u/<uid>/`), then `feed/<uid>`, `dm/<uid>`, `apply/<uid>`,
  `reports/<uid>`, `data/users/<uid>/dmkey` and `vault/<uid>`, then the account. A step that fails leaves the
  account, so trying again finishes. The phone's progress, photos and settings stay.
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
6. When `firebase/firestore.rules` or `firebase/storage.rules` change, paste and publish them again. The Storage
   rules now let a person list their own folder, so that deleting an account deletes every picture in it; with the
   older rules it deletes only the pictures that the person's posts, stories and profile still name.

## How to check your work

Flutter 3.50.3, and Java 21 for the Android build. Before you push:
1. `flutter analyze` → "No issues found!"
2. `tools/test.sh` (every test, in the Europe/Paris time zone the fixtures were made in) → "All tests passed!"
3. Screens: `TZ=Europe/Paris flutter test test_screens` draws the pages into `test_screens/out/`. Look at them, and
   compare them with the last run's.
4. Crypto against WebCrypto: `tools/test.sh test/crypto_test.dart && node tools/check_dart_crypto.cjs`.
5. The community against the Firebase emulators: `tools/firebase-test/README.md` (the rules, the web app's
   two-person test, and `cross.cjs`: the web app and the Flutter app on an Android emulator, each reading what the
   other wrote). An Android emulator started from a shell with proxy variables takes them as the phone's proxy,
   and the app then can't reach the Firebase emulators: start it without them, or clear the phone's proxy with
   `adb shell settings delete global global_http_proxy_host` (and `_port`, `_exclusion_list`,
   `global_proxy_pac_url`), then `adb shell settings put global http_proxy :0`.
6. On a phone: `flutter build apk --release --target-platform android-arm,android-arm64`, then
   `tools/check_apk.sh build/app/outputs/flutter-apk/app-release.apk com.nafas.app Nafas`: the key, the package,
   the name, native code for ARM only, compressed, with 16 KB pages, the reminders' permissions (and no exact alarm)
   and the widget. A fourth argument checks the versionCode; it checks an `.aab` too.
   The Kotlin tests (the widget, taps from outside): `cd android && ./gradlew :app:testDebugUnitTest`.
7. The website: in `tools/site/`, `npm ci && npm test`, then `node build.cjs --out ../../build/site` and open
   `build/site/index.html`. With the store kit: first `TZ=Europe/Paris flutter test test_store` (the pictures, into
   `build/store/`), then add `--store ../../build/store`, and look at the pictures.
8. Deleting an account on the website, against the Firebase emulators: in `tools/firebase-test/`,
   `npm run emulators`, and `npm run delete` in a second shell.

## Releases and previews

- **Release**: every push to `main` runs "Build APK" (`.github/workflows/build-apk.yml`): the tests, then the APK,
  the Kotlin tests and `Nafas.aab`, each checked by `tools/check_apk.sh`. Only `Nafas.aab`, for the Play Store, is
  published, as the latest release `v1.1.<run>`, with the run number as the versionCode: Nafas is sold on Google
  Play, so no APK goes out. The releases up to v1.1.13 carried one: to take those copies down, delete the releases
  on GitHub (Releases → the release → Delete; the tags and the code stay). Run by hand on another branch, it builds
  and checks everything and publishes nothing.
- **Preview**: every push to `flutter` runs "Flutter preview": the tests, then a preview APK (`com.nafas.app.preview`,
  "Nafas Flutter", which would install next to Nafas), checked and published nowhere. To try a build on a phone, use
  the Play Console's internal testing (see Google Play). `[skip ci]` in a commit message skips it.
- **Website**: every push to `main`, and each day, runs "Website" (`.github/workflows/site.yml`): it draws the store
  pictures, tests and builds the website with the store kit, and replaces the `gh-pages` branch with one commit of
  it when it changed.

## The website

https://yassine1158.github.io/nafas-android/, built by `tools/site/build.cjs` from the app's own texts and
published by the "Website" workflow:
- **privacy.html**: the privacy policy, the same `priv.*` texts as the app's privacy page, in the 10 languages (the
  visitor's language first; English first without JavaScript). Google Play asks for this address.
- **delete.html**: deletes a community account without the app: sign in with the email and password, confirm, and
  it runs the app's steps (Firebase JS SDK, bundled by esbuild into firebase.js). Google Play asks for this too.
- **store.html**: the store kit: each store language's listing texts and pictures, to copy and download into the
  Play Console, from a phone too. Kept out of search engines.
- **index.html**: what Nafas is, with links to the rest, and the way to Google Play: "Soon on Google Play" until
  Nafas's listing is up, then a link to it (`playUrl` in `lib/app_info.dart`). The workflow asks Google Play each
  day (the listing answers 200 once Nafas is out), so the link appears within a day; `node build.cjs --on-play`
  builds it by hand. No APK is offered.

Every text is escaped (`esc()`), and Arabic and Derja read right to left. The addresses and the contact are in
`lib/app_info.dart`, which the app and the website both read. The policy gives `contactEmail` as the way to reach
us (left empty, it would send people to the GitHub issues page); the Play listing shows the same address.

**Once, on GitHub**: Settings → Pages → Build and deployment → Source "Deploy from a branch", branch `gh-pages`,
folder "/ (root)" → Save. The site is up a minute later, and again whenever a push to `main` or the daily run
changes it. GitHub pauses the daily run after 60 days without a push: Actions → Website → Run workflow runs it by
hand.

## Google Play

### What's ready
- Nafas is sold, for 0.99 US dollars, so nothing gives it away: releases carry only `Nafas.aab`, the website sends
  people to Google Play, and no listing, store picture, welcome page or website text calls it free
  (`test/store_listing_test.dart`). Inside, it has no ads and nothing to buy.
- `Nafas.aab` in every release: target API 36, signed with `signing/nafas.keystore`. The release check
  (`tools/check_apk.sh`) refuses one with another key or package, or native code without 16 KB pages.
- In the app: the privacy policy (Me → Privacy policy), the community rules accepted before joining, reports of
  posts, replies, stories and people, blocking, Delete my account (Me → Settings), and the health page's note
  that it doesn't replace a doctor.
- On the website: the privacy policy and the account deletion page.
- The listing in 8 languages, en-US, ar, fr-FR, es-ES, de-DE, it-IT, tr-TR, pt-BR (Play has no Tunisian Arabic;
  the Arabic listing serves it): the texts in `fastlane/metadata/android/<locale>/`, the pictures drawn by
  `test_store/`, both on the store kit, https://yassine1158.github.io/nafas-android/store.html.

### In the Play Console, once
1. **Account**: https://play.google.com/console, a personal account: 25 US dollars once, and an identity check.
   Developer name: Yassine Chaabane (ArmaDev). The listing shows a contact email: the one in `lib/app_info.dart`
   (`contactEmail`), so the app, the website and Play give the same address.
2. **Payments profile**, to be paid: Setup → Payments profile → create one (it opens Google's payments center):
   your legal name and address in Tunisia, a bank account that takes US dollars (Play pays Tunisia in dollars),
   and the tax information Google asks for. It links to this Play Console once and for good. Google keeps 15% of
   each sale and pays once a month, from the 15th, for the month before, by bank transfer once you are owed at
   least 100 US dollars (until then it carries over): at 0.99 a copy, some 120 to 150 sales, as Google first takes
   out the tax of the buyer's country where there is one.
3. **Create app**: name "Nafas: Quit Smoking", default language English (United States), App, **Paid**. Choose Paid
   now: a free app can never become paid later (a paid one can become free).
4. **Store listing** (Store presence → Main store listing), from the store kit's en-US part: title, short and full
   description, the icon (icon.png at the top of the kit), the feature graphic and the six phone screenshots. Then
   Translations → add your own: ar, fr-FR, es-ES, de-DE, it-IT, tr-TR, pt-BR, each with its texts, feature graphic
   and screenshots. Store settings: category Health & Fitness, website https://yassine1158.github.io/nafas-android/.
5. **Price**: Monetize with Play → Products → App pricing → Set price: 0.99 US dollars. Play turns it into each
   country's currency and adds tax where it must; any country's price can be changed there.
6. **App content** (under Policy):
   - Privacy policy: https://yassine1158.github.io/nafas-android/privacy.html
   - App access: some functionality is restricted: the community needs an account, which anyone can make in the
     app (Community → Join). Give Google a test account: make one in the app with an address you own.
   - Ads: none. Advertising ID: not used.
   - Content rating: the app's main purpose is health, not social networking, so take the category for other
     apps. No violence, sexual content, crude language or gambling from the app; tobacco is mentioned only to help
     quit; users talk to each other and share posts and pictures (moderated, with reports and blocking); no
     location shared; nothing to buy inside the app (the price is paid on Play, before the download).
   - Target audience: 18 and over only.
   - News app: no. Government app: no. Financial features: none.
   - Health apps: tick what fits Nafas: help to quit smoking (addiction support), breathing exercises
     (relaxation, stress) and workouts (fitness). It is not a medical device, and it doesn't diagnose or treat.
7. **Data safety**:
   - Collects or shares user data: yes. Encrypted in transit: yes. A way to ask for deletion: yes; delete account
     URL https://yassine1158.github.io/nafas-android/delete.html.
   - Collected, not shared, optional (only from people who join the community), for App functionality and
     Account management:
     - Personal info: Email address; Name (the nickname, and a doctor's name); User IDs; Other info (the bio, and
       a doctor's specialty, country and registration number).
     - Health and fitness: Health info (the days smoke-free on posts, and on the profile if shown).
     - Photos and videos: Photos (in posts, stories and profiles).
     - Messages: Other in-app messages. Their text is end-to-end encrypted, which Google lets you leave out, but
       who a message is for and when are not encrypted, so declare them.
     - App activity: App interactions (cheers, follows, last active, reports); Other user-generated content
       (posts, replies, stories).
   - Nafas itself collects nothing else: no location, contacts, phone number, financial info (Google Play takes
     the payment, and Nafas never sees it), files, calendar, audio, browsing, crash logs or analytics. What stays
     on the phone (progress, journal, face photos, settings) is not collected.
   - Firebase's own SDKs collect a little themselves (Authentication: IP addresses, against abuse): read
     https://firebase.google.com/docs/android/play-data-disclosure and add what it lists for Authentication, Cloud
     Firestore and Cloud Storage.

### App signing
At the first release, Play asks who keeps the key that signs the app for phones. Let Google create and keep it
(the default choice): `signing/nafas.keystore`, which signs the `Nafas.aab` from Releases, then is only the
upload key. That key is public in this repository, so an app signed with it could be updated by anyone who copies
it; Google's key stays private. The cost: a phone that installed Nafas from GitHub (the APKs of the releases up to
v1.1.13) has the other signature, so it takes the Play app only after uninstalling, which erases its progress on
that phone (the community account stays: sign in again). The other choice, uploading `signing/nafas.keystore` as
the signing key, spares those phones but signs Play's app with a public key. Not recommended.

### Testers, then production
A new personal account must run a closed test first: at least 12 testers opted in for 14 days in a row. Nafas is
paid, and closed testers buy it like anyone (0.99 each). To spare them, give each a promo code (Monetize with Play
→ Promo codes, up to 500 a quarter), redeemed in the Play Store app (profile picture → Payments & subscriptions →
Redeem gift code); Google doesn't promise that codes redeem before the app is in production, and if one doesn't,
the tester buys it. Internal testing (Testing → Internal testing, up to 100 testers by email) installs free and
suits your own phones, but doesn't count for production.
1. Testing → Closed testing → Create track → Create release: upload `Nafas.aab` from the latest release
   (https://github.com/yassine1158/nafas-android/releases/latest), add a release note, then review and roll out.
2. Testers: a list of their Google account addresses (or a Google group), at least 12. Send them the opt-in link
   from the track's Testers tab: they accept, install Nafas from Play, and keep it for 14 days.
3. After the 14 days: Dashboard → Apply for production, and answer the questions about the test. Google reviews
   it.
4. Production → Create release → the same `Nafas.aab` or a newer one → roll out.

### Updates
Every push to `main` makes a release with a new `Nafas.aab` and a higher versionCode (the run number), and redraws
the store kit. To update Play: the track → Create release → upload it → roll out. Listing texts: edit
`fastlane/metadata/android/<locale>/`, push, then paste them from the store kit. If what the community keeps or
shows changes: the privacy texts, `privacyDate`, and the Data safety answers.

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
- uploading to Google Play from the release workflow: `fastlane supply` reads `fastlane/metadata/android` as it
  is, and needs a Play service account
- the block list in the community account, so that it follows you to a new phone
- iPhone: Flutter builds the same app for iOS (`flutter create --platforms ios .`, then a Mac with Xcode and
  Firebase's iOS settings)
