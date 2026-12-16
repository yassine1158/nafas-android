# Nafas — developer guide

Nafas is a quit-smoking app by Yassine Chaabane. It is a web app (HTML/CSS/JS, no framework, no build step)
wrapped in an Android WebView. Code, comments and commit messages are in English.

## Where things are

```
app/src/main/java/com/nafas/app/MainActivity.kt   WebView wrapper (Kotlin)
app/src/main/res/                                 theme, colours (values = light, values-night = dark mode)
app/src/main/assets/www/                          THE WEB APP (all features live here)
.github/workflows/build-apk.yml                   builds Nafas.apk on every push to main → GitHub Releases
firebase/                                         Firestore + Storage security rules (firebase.json for the CLI/emulators)
tools/mock.js, tools/test_pages.py                headless-Chrome page tour with a stand-in community backend
tools/test_nav.cjs                                Back button, place keeping, touch, keyboard, fonts, bar colours
tools/audit_layout.cjs                            layout audit: every page/dialog × 10 languages with fake Android bars
tools/check_labels.js                             every label in all 10 languages
tools/firebase-test/                              rules tests + two-person end-to-end test against the Firebase emulators
tools/firebase-sdk/                               rebuilds www/vendor/firebase.js (esbuild bundle of the Firebase SDK)
```

### Android wrapper
- `WebViewAssetLoader` serves `assets/www` at `https://appassets.androidplatform.net/assets/www/index.html`
  (a secure origin, so localStorage, IndexedDB and `crypto.subtle` work).
- File chooser (photo buttons); external links open in the browser.
- **Back button**: MainActivity asks the page, `window.nafasBack()` (`js/app/nav.js`). It answers `'done'` (it
  closed what was open or went back a page), `'exit'` (Today with nothing open: leave the app) or `'web'` (something
  broke: the browser history is used).
- **Edge to edge** (Android 11+, forced by Android 15): the page draws under the status bar and the navigation bar.
  A WebView ignores padding and its `env(safe-area-inset-*)` can stay 0, so MainActivity sends the bars' sizes to
  the page (`NafasAndroid.insets()`, then `nafasInsets({t,r,b,l,k})` on changes; `k` is the keyboard's height) and
  `js/app/insets.js` turns them into the CSS variables `--sat/--sar/--sab/--sal`. **In CSS always use those, never
  `env(safe-area-inset-*)`.** While the keyboard is open, `<html>` has the class `kb` and the tab bar steps aside.
  The keyboard is the bottom padding of the WebView's frame (the page shrinks above it). Below Android 11 the
  system keeps the page between the bars.
- **Bar colours**: the clock and status icons are always white (the page's top is the band). The page tells the app
  which navigation buttons it needs (`NafasAndroid.navIcons('dark' | 'light')`, from `insets.js`): dark ones over a
  light page, light ones over the dark screens (intro, craving, celebration, story, workout, game, an open window)
  and in dark mode. Android 8.0 has a black navigation bar, 8.1 to 10 a bar in the tab bar's colour.
- **Dark mode** follows the phone: `res/values-night` gives a dark theme, so the WebView reports
  `prefers-color-scheme: dark` and the web app uses its dark palette. `uiMode` is not in the manifest's
  `configChanges`, so the screen is rebuilt when the phone switches.
- AGP 8.7.3, Kotlin 2.0.21, Gradle 8.9, compileSdk/targetSdk 35, minSdk 26, dependency `androidx.webkit:webkit`.
- The repo has `gradle/wrapper/gradle-wrapper.properties` but **no gradle-wrapper.jar / gradlew**: Android Studio
  and the CI (`gradle/actions/setup-gradle` with version 8.9, then `gradle assembleDebug`) don't need them.
  Run `gradle wrapper --gradle-version 8.9` locally if you want `./gradlew`.
- Debug build, signed with the fixed key `signing/nafas.keystore` (alias `nafas`, password `nafas-app`, set in
  `app/build.gradle.kts`). **Never change or delete it**: a new key means Android refuses to update the installed
  app, and uninstalling erases the phone's data. Fine while the repo is private; before making it public, move the
  key to GitHub secrets. For Play Store: release signing config + upload key in GitHub secrets.

### Web app (`app/src/main/assets/www`)
Classic `<script>` files (no modules, no bundler) loaded **in the order listed at the bottom of index.html**.
Top-level `const`/`let`/`function` of every file share ONE global scope:
- **never declare the same top-level name in two files** (check: concatenate all scripts in load order and run
  `node --check` on the result),
- never name a top-level binding like a browser global (`top`, `name`, `location`, `status`, `history`…).

| File | Role |
|---|---|
| `core.js` | pure logic, no DOM (stats, milestones, badges, money, validation, community data cleaning: `cleanFeed`, `trimFeed`, `buildFeed`, `buildPeople`, `cleanDm`…). Runs in Node too: `node -e "const C=require('./core.js')…"` |
| `i18n.js` + `lang/*.js` + `lang/extra.js` | 10 languages: en, fr, aeb (Tunisian Derja, Arabic letters), aeb-latn (Derja, Latin letters), ar, es, de, it, pt, tr. `lang/extra.js` holds the keys added for pages/community. **Every new user-facing string = a new key in all 10 languages.** `t('key', {n: …})`; in HTML `data-t`, `data-tp` (placeholder), `data-ta` (aria-label). Arabic is RTL: use logical CSS (`inset-inline-start`, `margin-inline-end`). |
| `rig.js` | the animated figure of the workouts |
| `js/app/base.js` | shared helpers: `$`, `$$`, `esc`, `ic()`, `buzz`, `reduced()`, `holdable`, formatting (`money`, `fmtInt`, `fmtDur`, `pct`, `iso`), `applyLang`, `addEvent`, `touchProfile`, `fitText`, `toast` |
| `js/app/router.js` | **one page per feature.** `page(id, {tab, parent, title, bar, group, ok, render, tick, enter, leave})`, `onInit(fn)` for event wiring, `go(id)`, `showView()`, `renderAll()` |
| `js/app/nav.js` | going back like an Android app: its own list of visited pages (tabs don't pile up), each page's scroll place, `closeLayer()` (closes the top window or full-screen view), `window.nafasBack()` for the Back button; tapping the tab you are on scrolls to the top |
| `js/app/store.js` | `state` (profile + events) in localStorage key **`nafas.v1`**, on this device only (never break old saved data; read every saved value defensively: it may be old, empty or damaged) |
| `js/app/insets.js` | loaded in `<head>`: the Android system bars' sizes → CSS `--sat/--sar/--sab/--sal` (browser: `env()`), the keyboard (`html.kb`), the navigation buttons' colour |
| `js/app/firebase-config.js` | the Firebase web config (`window.NAFAS_FIREBASE`). Empty `apiKey` = community off; empty `storageBucket` = no photo uploads |
| `js/app/backend.js` | `backend`: one door to the online services (Firebase). `backend.use('db'\|'user'\|'assets')`, `backend.blobUrl(id)`, `backend.account.signUp/signIn/reset/signOut/email`. The page tests put a stand-in in `window.NAFAS_TEST_BACKEND` (`tools/mock.js`) |
| `js/app/boot.js` | runs all `onInit`, hash routing, 1-second tick, starts everything. Loaded last. |
| `js/features/*.js` | today, money, health (+ symptoms), progress (+ badges, triggers, journal), photos (face journal, IndexedDB, never uploaded), sos (craving breathing, slips), move (workouts), games, me (hub, prefs, reasons), onboarding, currency, celebrate |
| `js/community/*.js` | data (shared state `com`, db subscriptions, writes, uploads, `avatar`, `personRow`, `comWait()`), account (sign up / sign in / reset / sign out card, Settings panel), feed (+ single post), stories, create, explore, profile (+ edit dialog), activity, messages (end-to-end encrypted DMs: ECDH P-256 + AES-GCM, private key in `data/users/<id>/dmkey`), doctors (+ moderation) |
| `css/*.css` | fonts, base, onboarding, today, health, progress, overlays, move, desktop, rtl, theme (cobalt look), pages (sub-page bar, community bar, tiles, Me hub), community, motion — loaded in that order |

Navigation: 5 bottom tabs `#home` (Today), `#health`, `#community`, `#move` (Activity), `#me`. Sub-pages show a back
bar (`#subBar`); community pages show the Instagram-style bar (`#cmBar`). Settings is `#prefs`.
**No element `id` may be a page name** (`#badges`, `#journal`…): the browser jumps to that element when the page
opens, so it opens scrolled down (`tools/audit_layout.cjs` checks this).

Feel (`css/motion.css`, `css/base.css`): every button, link and tile shrinks a little while pressed (`scale`, in
`:where()` so it never outweighs a component's own rule), a new page fades in (off with "reduce animations"), the
text of controls can't be selected by a long press (fields, messages, comments and bios can).

CSS class names: style a generic word (`.big`, `.num`, `.card`…) only inside its component (`.ringNum`, `.uNums b`);
a global `.big{…}` once leaked a tight letter-spacing into every other `.big` and squeezed their text.
Numbers and short labels that must stay on one line (money, counts, stat tiles) get the class `fit`: `fitText()`
(run after every render, tick, resize and when a font finishes loading) shrinks them down to 60% so they never
spill out of their box. A long word in a narrow box (German) gets a soft hyphen (`­`) in its translation.

Pictures (`img/`): a `url()` in a stylesheet is relative to `css/`, so write `url(../img/x.jpg)`; declare a picture in
the same stylesheet that uses it (e.g. `.phRun{--ph:url(../img/run.jpg)}`), never in an inline `style`.

Look: cobalt `#1846d1` band, sky `#9fe4ff` on the band, white cards on `#f4f7fd`, coral only for the craving button
and slips; tokens in `:root` of `css/base.css` (light + dark). Fonts Sora (numbers, titles) + Figtree (text), IBM Plex
Sans Arabic + Noto Kufi Arabic for Arabic: bundled in `www/fonts/` (SIL Open Font License, texts there) and declared
in `css/fonts.css`, so the app looks the same without internet. The two Latin files are preloaded in `index.html`.

Security: anything that comes from storage, the db or other people is text, never markup — always `esc()` it
before it goes into an HTML string, or use `textContent`.

## Community backend: Firebase

The community (posts, stories, profiles, follows, encrypted messages, photos) runs on **Firebase** (Auth
email+password, Firestore, Storage) through `js/app/backend.js`, which gives the community code a small surface:
`collection(path).orderBy().limit().onSnapshot/get/doc`, `doc(path).get/set/delete/onSnapshot`, snapshots
`{id, exists, data(), metadata.fromCache}`, `user.id/isOwner/can`, `assets.upload/delete`. Refused writes reject with
code `not_granted`. The community code only calls `backend.*`, never Firebase directly.

- **SDK**: `www/vendor/firebase.js`, one classic script (esbuild IIFE → `window.NafasFirebase`), loaded only when the
  config is filled. Auth uses `initializeAuth` without a popup/redirect resolver, so nothing loads from
  apis.google.com. Rebuild: `bash tools/firebase-sdk/build.sh [version]`.
- **States**: `com.st` is `off` (no backend), `signin` (not signed in → account card `#acForm` on the feed),
  `loading`, `ready`, `error`. Other community pages show `comWait()` while not ready.
- **Listeners**: Firestore only says "confirmed by the server" for a doc that an open list already holds if metadata
  changes are asked for; `backend.js` asks and passes on only data or `fromCache` changes. Without that, `mineReady`
  / `myDmReady` never turn true after a restart and nobody can post.
- **Private data** (`data/users/<uid>/…`, i.e. the messages' private key `dmkey`): encrypted on the phone with a random
  vault key (`{v, iv, ct}`, AES-GCM bound to the path). The vault key is in `vault/<uid>`, locked with
  PBKDF2(password, 600k); the phone keeps it in localStorage `nafas.vault.<uid>`. So the Firebase project's owner
  can't read messages. Signed in but no vault key on the phone → signed out (sign in again). Password reset → new
  vault and new message key; older messages show "can't be read".
- **Owner (moderator)**: has a doc `owners/<uid>` made by hand in the Firebase console.
- **Pictures**: id `<uid>_<name>`, stored at `u/<uid>/<name>`, shown from
  `https://firebasestorage.googleapis.com/v0/b/<bucket>/o/u%2F<uid>%2F<name>?alt=media` (public read, own-folder writes).
  Storage needs the Blaze plan; without a bucket, photo buttons show "photos can't be uploaded here".
- **Rules**: `firebase/firestore.rules`, `firebase/storage.rules` — each person writes only their own docs, shapes and
  sizes checked, banned people (`mod/state.banned`) can't write, private data only encrypted.

Community data model (one public doc per person, written only by that person):
- `feed/<uid>`: `{nick, last, bio, av (asset id), since (quit date, if shown), posts[{id, at, text, img, mood, day}], replies[{id, to: 'uid:postId', at, text}], hearts['uid:id'], stories[{id, at, text, img, bg}], follow[{u, at}]}`
- `dm/<uid>`: `{pub (JWK P-256), out[{id, to, at, iv, ct}]}` — messages that person sent, encrypted
- `mod/state`: `{hidden[], banned[], doctors{uid: {name, spec}}}` (owner only); `apply/<uid>`, `reports/<uid>`
- `vault/<uid>`, `owners/<uid>`; images in Storage

### Firebase setup (once, in the console)
1. Create a project; add a **Web app**; copy its config into `js/app/firebase-config.js`.
2. Authentication → Sign-in method → **Email/Password** on.
3. Firestore Database → create (production mode) → Rules: paste `firebase/firestore.rules` → Publish.
4. (Photos) Upgrade to Blaze → Storage → Get started → Rules: paste `firebase/storage.rules` → Publish; put the bucket
   name (`<project>.firebasestorage.app`) in `storageBucket`.
5. Owner: sign up in the app, copy your User UID (Authentication → Users), Firestore → collection `owners` → document
   with that UID as its ID (any field, e.g. `at`).

## How to check your work

1. Syntax: `node --check` each file, and the concatenation of all scripts in load order.
2. Labels: `node tools/check_labels.js` (every `t('…')` / `data-t` key exists in all 10 languages).
3. Page tour: `pip install playwright && playwright install chromium`, then `python3 tools/test_pages.py aeb`
   (and `en`, `ar`). It serves the app with a stand-in community (`tools/mock.js`: sample people, posts, a doctor),
   opens every page, saves screenshots in `tools/shots/` and prints console errors. Look at the screenshots.
4. Navigation and feel: `node tools/test_nav.cjs` (Back button, place keeping, tabs, pressed controls, keyboard,
   page fade, bundled fonts, navigation-button colours). Must end with "0 failed".
5. Layout: `node tools/audit_layout.cjs [langs] [width]` (default all 10 languages, 384px; also `360`, `STRESS=1`
   for a long quit with big numbers, `DARK=1` for dark mode). Fakes the Android bars, opens every page, the intro,
   onboarding, dialogs, games and workouts, and reports squeezed/overflowing/cut-off text, controls under the bars,
   pages that open scrolled down or light no tab, broken images and errors. Screenshots in `tools/shots/audit/`.
   Must say "no problems".
6. Firebase (community): `tools/firebase-test/README.md` — rules tests and a two-person end-to-end test against the
   emulators (`npm run emulators`, then `npm run rules` and `npm run e2e`). Look at `tools/shots/fb-*.png`.
7. Android: `gradle assembleDebug`, then push to `main` → GitHub Actions "Build APK" → Release `v1.0.<run>` with
   `Nafas.apk`. Install it from https://github.com/yassine1158/nafas-android/releases/latest on the phone.

## Ideas for later
- signed release APK / Play Store listing
- phone notifications (daily promise reminder, milestones) via the Android side
- a backup of the progress (profile + events) in the Firebase account, to move to a new phone
