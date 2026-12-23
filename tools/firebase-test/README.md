# Firebase tests (community in the Android app)

Three tests against the Firebase emulators (no real project, no account needed, project `demo-nafas`):

- `rules.test.cjs`: `firebase/firestore.rules` and `firebase/storage.rules` (each person writes only their own
  docs, the owner writes `mod/state`, banned people can't write, private data only encrypted, pictures only in
  your own folder…).
- `e2e.cjs`: the real app in headless Chromium, two people: sign up, join, text + photo posts, cheers, replies,
  follows, end-to-end encrypted messages both ways, sign out and in again, a password change, the owner's
  moderation page, and that nothing loads from apis.google.com. Screenshots in `tools/shots/fb-*.png`.
- `cross.cjs`: the web app and the Flutter app (branch `flutter`) side by side on the same emulators. The web
  app (account W, headless Chromium) and `integration_test/community_test.dart` (account F, on an Android
  emulator, built with `--dart-define=NAFAS_EMU=10.0.2.2`) each wait for what the other wrote: W posts and
  writes to F; F posts, cheers and answers W's post and answers W's message; each reads the other's words in
  its own screens. Then the phone signs in as W and the web app as F: the vault and the messages key that the
  other app made open, old messages included. Both sign out. Both sides end with `ok`.

Needs Node 20+, Java 21+ (Firestore and Storage emulators) and Playwright with Chromium
(`require('playwright')` must work).

```bash
cd tools/firebase-test && npm install
npm run emulators          # leave it running (first start downloads the emulators)
npm run rules              # in a second terminal
npm run e2e
```

`cross.cjs` also needs Flutter on the `PATH` and an Android emulator (`adb devices` shows it; another device
id in `NAFAS_DEVICE`, default `emulator-5554`). It clears the emulators, then starts
`flutter test integration_test/community_test.dart --dart-define=NAFAS_EMU=10.0.2.2 -d <device>` itself
(`--no-phone`: start it yourself once the web side says it is waiting). Only debug builds may talk plain http
to the emulators (`android/app/src/debug/res/xml/network_security_config.xml`).

```bash
node tools/firebase-test/cross.cjs   # from the repository root, with the emulators running
```
