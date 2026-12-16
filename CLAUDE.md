# Nafas — guide for Claude Code

Nafas is a quit-smoking app by Yassine Chaabane. It is a web app (HTML/CSS/JS, no framework, no build step)
wrapped in an Android WebView. **Talk to Yassine in Tunisian Derja (Latin letters, like "chnowa", "7ell", "3la")**,
short and clear; code, comments and commit messages stay in English.

## Where things are

```
app/src/main/java/com/nafas/app/MainActivity.kt   WebView wrapper (Kotlin)
app/src/main/assets/www/                          THE WEB APP (all features live here)
.github/workflows/build-apk.yml                   builds Nafas.apk on every push to main → GitHub Releases
tools/mock.js, tools/test_pages.py                headless-Chrome page tour with a fake backend
```

### Android wrapper
- `WebViewAssetLoader` serves `assets/www` at `https://appassets.androidplatform.net/assets/www/index.html`
  (a secure origin, so localStorage, IndexedDB and `crypto.subtle` work).
- File chooser (photo buttons), back button → `webView.goBack()` (the app routes on `#hash`),
  system-bar insets applied as padding (Android 15 is edge-to-edge), external links open in the browser.
- AGP 8.7.3, Kotlin 2.0.21, Gradle 8.9, compileSdk/targetSdk 35, minSdk 26, dependency `androidx.webkit:webkit`.
- The repo has `gradle/wrapper/gradle-wrapper.properties` but **no gradle-wrapper.jar / gradlew**: Android Studio
  and the CI (`gradle/actions/setup-gradle` with version 8.9, then `gradle assembleDebug`) don't need them.
  Run `gradle wrapper --gradle-version 8.9` locally if you want `./gradlew`.
- Debug-signed APK only for now. For Play Store: release signing config + keystore in GitHub secrets.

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
| `js/app/base.js` | shared helpers: `$`, `$$`, `esc`, `ic()`, `buzz`, `reduced()`, `holdable`, formatting (`money`, `fmtInt`, `fmtDur`, `pct`, `iso`), `applyLang`, `addEvent`, `touchProfile`, `toast` |
| `js/app/router.js` | **one page per feature.** `page(id, {tab, parent, title, bar, group, ok, render, tick, enter, leave})`, `onInit(fn)` for event wiring, `go(id)`, `showView()`, `renderAll()` |
| `js/app/store.js` | `state` (profile + events) in localStorage key **`nafas.v1`** (never break old saved data), sync to the claude.ai account when available |
| `js/app/boot.js` | runs all `onInit`, hash routing, 1-second tick, starts everything. Loaded last. |
| `js/features/*.js` | today, money, health (+ symptoms), progress (+ badges, triggers, journal), photos (face journal, IndexedDB, never uploaded), sos (craving breathing, slips), move (workouts), games, me (hub, prefs, reasons), onboarding, currency, celebrate |
| `js/community/*.js` | data (shared state `com`, db subscriptions, writes, uploads, `avatar`, `personRow`), feed (+ single post), stories, create, explore, profile (+ edit dialog), activity, messages (end-to-end encrypted DMs: ECDH P-256 + AES-GCM, private key in `data/users/<id>/dmkey`), doctors (+ moderation) |
| `css/*.css` | base, onboarding, today, health, progress, overlays, move, desktop, rtl, theme (cobalt look), pages (sub-page bar, community bar, tiles, Me hub), community, motion — loaded in that order |

Navigation: 5 bottom tabs `#home` (Today), `#health`, `#community`, `#move` (Activity), `#me`. Sub-pages show a back
bar (`#subBar`); community pages show the Instagram-style bar (`#cmBar`). Never use the hash names `settings`,
`sidebar`, `customize`, `upgrade`, `downloads`, `comment-*` (claude.ai reserves them) — settings page is `#prefs`.

Look: cobalt `#1846d1` band, sky `#9fe4ff` on the band, white cards on `#f4f7fd`, coral only for the craving button
and slips; tokens in `:root` of `css/base.css` (light + dark). Fonts Sora + Figtree (+ IBM Plex Sans Arabic).

Security: anything that comes from storage, the db or other people is text, never markup — always `esc()` it
before it goes into an HTML string, or use `textContent`.

## The big limitation: the community needs claude.ai

The original app is an artifact on claude.ai (https://claude.ai/artifact/4pupHkudjNJxpR8KYtz3nr). Its community,
account sync and photo uploads use the claude.ai runtime: `window.claude.use('db' | 'user' | 'assets')`.
**In the APK `window.claude` does not exist**, so `com.st === 'off'`: the community pages show "community off",
everything else works offline on the phone.

Community data model (one public doc per person, written only by that person):
- `feed/<uid>`: `{nick, last, bio, av (asset id), since (quit date, if shown), posts[{id, at, text, img, mood, day}], replies[{id, to: 'uid:postId', at, text}], hearts['uid:id'], stories[{id, at, text, img, bg}], follow[{u, at}]}`
- `dm/<uid>`: `{pub (JWK P-256), out[{id, to, at, iv, ct}]}` — messages that person sent, encrypted
- `mod/state`: `{hidden[], banned[], doctors{uid: {name, spec}}}` (owner only); `apply/<uid>`, `reports/<uid>`
- images: `/_blob/<asset id>`

To make the community work in the APK, replace that runtime with a real backend (e.g. Firebase Auth + Firestore +
Storage) behind the same small surface the app uses (`collection().onSnapshot`, `doc().get/set/delete`,
`user.id()`, `assets.upload/delete`), keeping the same document shapes and the same "each person writes only their
own doc" rules.

## How to check your work

1. Syntax: `node --check` each file, and the concatenation of all scripts in load order.
2. Labels: every `t('…')` / `data-t` key exists in `I.STR.en` and the 9 other languages.
3. Page tour: `pip install playwright && playwright install chromium`, then `python3 tools/test_pages.py aeb`
   (and `en`, `ar`). It serves the app, fakes db/user/assets with `tools/mock.js` (sample people, posts, a doctor),
   opens every page, saves screenshots in `tools/shots/` and prints console errors. Look at the screenshots.
4. Android: push to `main` → GitHub Actions "Build APK" → Release `v1.0.<run>` with `Nafas.apk`.
   Yassine installs it from https://github.com/yassine1158/nafas-android/releases/latest on his phone.

## Ideas Yassine may ask for next
- community working in the APK (own backend, see above)
- signed release APK / Play Store listing
- phone notifications (daily promise reminder, milestones) via the Android side
- fonts bundled offline (now loaded from Google Fonts, falls back to system fonts without internet)
