# Firebase tests (community in the Android app)

Two tests against the Firebase emulators (no real project, no account needed, project `demo-nafas`):

- `rules.test.cjs`: `firebase/firestore.rules` and `firebase/storage.rules` (each person writes only their own
  docs, the owner writes `mod/state`, banned people can't write, private data only encrypted, pictures only in
  your own folder…).
- `e2e.cjs`: the real app in headless Chromium, two people: sign up, join, text + photo posts, cheers, replies,
  follows, end-to-end encrypted messages both ways, sign out and in again, a password change, the owner's
  moderation page, and that nothing loads from apis.google.com. Screenshots in `tools/shots/fb-*.png`.

Needs Node 20+, Java 21+ (Firestore and Storage emulators) and Playwright with Chromium
(`require('playwright')` must work; in Claude Code's cloud sessions it is preinstalled).

```bash
cd tools/firebase-test && npm install
npm run emulators          # leave it running (first start downloads the emulators)
npm run rules              # in a second terminal
npm run e2e
```
