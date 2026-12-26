// Deletes a Nafas community account from the website, as the app's Settings → Delete my account does
// (lib/community/backend.dart deleteAccount): sign in with the email and password, ask once more, then delete
// the pictures (everything under u/<uid>/, or those the profile still names when listing is refused), the docs
// feed, dm, apply, reports, data/users/<uid>/dmkey and vault, then the account. Each step can be done again, so
// trying again after a failure finishes the job. Nothing on any phone changes.
(function () {
  'use strict';
  const F = window.NafasFirebase;
  const conf = JSON.parse(document.getElementById('fbconf').textContent);
  let fb = null;

  /** Firebase, started once; window.NAFAS_EMU (tests only) points it at the emulators and their project. */
  function firebase() {
    if (fb) return fb;
    const emu = window.NAFAS_EMU;
    const project = emu ? emu.conf : conf;
    const app = F.initializeApp(project);
    const auth = F.initializeAuth(app, { persistence: F.inMemoryPersistence });
    const db = F.initializeFirestore(app, {});
    const st = project.storageBucket ? F.getStorage(app) : null;
    if (emu) {
      F.connectAuthEmulator(auth, emu.auth, { disableWarnings: true });
      F.connectFirestoreEmulator(db, emu.firestore[0], emu.firestore[1]);
      if (st) F.connectStorageEmulator(st, emu.storage[0], emu.storage[1]);
    }
    fb = { auth, db, st };
    return fb;
  }

  const asset = /^[A-Za-z0-9_.-]{1,200}$/;

  /** The pictures [feed] names that are [uid]'s: its profile picture, its posts' and stories' (picturesIn). */
  function picturesIn(feed, uid) {
    const mine = (id) => typeof id === 'string' && id !== '.' && id !== '..' && asset.test(id) &&
      id.startsWith(uid + '_');
    const ids = new Set();
    if (!feed || typeof feed !== 'object') return ids;
    if (mine(feed.av)) ids.add(feed.av);
    for (const k of ['posts', 'stories']) {
      if (Array.isArray(feed[k])) for (const x of feed[k]) if (x && mine(x.img)) ids.add(x.img);
    }
    return ids;
  }

  /** Where picture [id] (`<uid>_<name>`) is kept: `u/<uid>/<name>`. */
  function blobPath(id) {
    const i = id.lastIndexOf('_');
    return i > 0 && i < id.length - 1 ? 'u/' + id.slice(0, i) + '/' + id.slice(i + 1) : null;
  }

  async function deletePictures(uid) {
    if (!fb.st) return;
    let paths;
    try {
      paths = (await F.listAll(F.ref(fb.st, 'u/' + uid))).items.map((r) => r.fullPath);
    } catch (e) {
      const feed = await F.getDoc(F.doc(fb.db, 'feed', uid));
      paths = Array.from(picturesIn(feed.data(), uid), blobPath).filter(Boolean);
    }
    for (const p of paths) {
      try {
        await F.deleteObject(F.ref(fb.st, p));
      } catch (e) {
        if (e.code !== 'storage/object-not-found') throw e;
      }
    }
  }

  async function deleteEverything(user) {
    const uid = user.uid;
    await deletePictures(uid);
    for (const p of ['feed/' + uid, 'dm/' + uid, 'apply/' + uid, 'reports/' + uid, 'data/users/' + uid + '/dmkey',
      'vault/' + uid]) {
      await F.deleteDoc(F.doc(fb.db, p));
    }
    await F.deleteUser(user);
  }

  /** What to tell after a failed sign-in or delete. */
  function why(form, e) {
    const code = (e && e.code) || '';
    if (/invalid-credential|invalid-login-credentials|wrong-password|user-not-found|user-mismatch/.test(code)) {
      return form.dataset.gone;
    }
    if (code === 'auth/invalid-email') return form.dataset.badEmail;
    if (code === 'auth/too-many-requests') return form.dataset.many;
    return form.dataset.err;
  }

  function wire(form) {
    const email = form.querySelector('input[type=email]');
    const pass = form.querySelector('input[type=password]');
    const go = form.querySelector('button[type=submit]');
    const forgot = form.querySelector('button.forgot');
    const msg = form.querySelector('.msg');
    const label = go.textContent;
    const say = (text, bad) => {
      msg.textContent = text;
      msg.className = 'msg' + (bad ? ' bad' : text ? ' ok' : '');
    };
    const busy = (on) => {
      go.disabled = forgot.disabled = on;
      go.textContent = on ? form.dataset.busy : label;
    };

    form.addEventListener('submit', async (ev) => {
      ev.preventDefault();
      if (!email.value.trim()) return email.focus();
      if (!pass.value) return pass.focus();
      busy(true);
      say('');
      firebase();
      let user = null;
      try {
        user = (await F.signInWithEmailAndPassword(fb.auth, email.value.trim(), pass.value)).user;
      } catch (e) {
        busy(false);
        say(why(form, e), true);
        return;
      }
      if (!window.confirm(form.dataset.askT + '\n\n' + form.dataset.ask)) {
        await F.signOut(fb.auth).catch(() => {});
        busy(false);
        return;
      }
      try {
        await deleteEverything(user);
        form.reset();
        say(form.dataset.done, false);
      } catch (e) {
        say(why(form, e), true);
      } finally {
        await F.signOut(fb.auth).catch(() => {});
        busy(false);
      }
    });

    // The buttons start disabled, so that without this script the form sends nothing anywhere.
    go.disabled = forgot.disabled = false;

    forgot.addEventListener('click', async () => {
      if (!email.value.trim()) {
        say(form.dataset.badEmail, true);
        return email.focus();
      }
      busy(true);
      say('');
      firebase();
      fb.auth.languageCode = form.dataset.lang;
      try {
        await F.sendPasswordResetEmail(fb.auth, email.value.trim());
        say(form.dataset.resetSent, false);
      } catch (e) {
        // As the app (community.dart forgot): an email with no account gets the same answer as one with an account.
        const code = (e && e.code) || '';
        if (code === 'auth/user-not-found') say(form.dataset.resetSent, false);
        else if (code === 'auth/too-many-requests') say(form.dataset.many, true);
        else if (code === 'auth/invalid-email' || code === 'auth/missing-email') say(form.dataset.badEmail, true);
        else say(form.dataset.err, true);
      } finally {
        busy(false);
      }
    });
  }

  document.querySelectorAll('form.del').forEach(wire);
})();
