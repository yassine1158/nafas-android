/* The community account in the Android app (Firebase, see js/app/backend.js): create an account or
   sign in with an email and a password, get a link to choose a new password, and sign out from
   Me → Settings. On claude.ai the platform's own account is used and none of this shows. */
const acc = { mode: 'up', busy: false, msg: '', bad: false };
// Firebase error code → what to tell the person
const ACC_ERR = {
  'auth/invalid-credential': 'acc.badLogin', 'auth/invalid-login-credentials': 'acc.badLogin', 'auth/wrong-password': 'acc.badLogin', 'auth/user-not-found': 'acc.badLogin',
  'auth/email-already-in-use': 'acc.taken', 'auth/weak-password': 'acc.weak', 'auth/password-does-not-meet-requirements': 'acc.weak',
  'auth/invalid-email': 'acc.badEmail', 'auth/missing-email': 'acc.badEmail', 'auth/too-many-requests': 'acc.many',
};
// The password-reset email comes in the app's language (Derja: Arabic or French).
const ACC_MAIL_LANG = { aeb: 'ar', 'aeb-latn': 'fr' };
const accEmail = () => $('#acEmail').value.trim();
const accEmailOk = v => v.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v);

function renderAccount() {
  const on = com.st === 'signin', up = acc.mode === 'up';
  $('#acForm').hidden = !on;
  if (!on) return;
  $$('#acMode [data-m]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.m === acc.mode)));
  $('#acPass').setAttribute('autocomplete', up ? 'new-password' : 'current-password');
  $('#acHint').hidden = !up;
  $('#acForgot').hidden = up;
  $('#acGo').textContent = t(acc.busy ? 'acc.busy' : up ? 'acc.up' : 'acc.in');
  $('#acGo').disabled = acc.busy;
  $('#acMsg').textContent = acc.msg ? t(acc.msg) : '';
  $('#acMsg').hidden = !acc.msg;
  $('#acMsg').classList.toggle('bad', acc.bad);
}
function accSay(key, bad) { acc.msg = key; acc.bad = !!bad; renderAccount(); }

async function accSubmit(e) {
  e.preventDefault();
  if (acc.busy) return;
  const email = accEmail(), pass = $('#acPass').value, up = acc.mode === 'up';
  if (!accEmailOk(email)) { accSay('acc.badEmail', true); $('#acEmail').focus(); return; }
  if (!pass || (up && pass.length < 8)) { accSay(up ? 'acc.weak' : '', true); $('#acPass').focus(); return; }
  acc.busy = true; accSay('', false);
  try {
    await backend.account[up ? 'signUp' : 'signIn'](email, pass);
    $('#acPass').value = '';
    acc.busy = false; acc.msg = '';
    startCommunity();
  } catch (err) {
    acc.busy = false;
    accSay(ACC_ERR[err && err.code] || 'com.err', true);
  }
}
async function accForgot() {
  if (acc.busy) return;
  const email = accEmail();
  if (!accEmailOk(email)) { accSay('acc.badEmail', true); $('#acEmail').focus(); return; }
  acc.busy = true; accSay('', false);
  try {
    await backend.account.reset(email, ACC_MAIL_LANG[lang] || lang);
    acc.busy = false; accSay('acc.resetSent', false);
  } catch (err) {
    acc.busy = false;
    const code = err && err.code;
    if (code === 'auth/user-not-found') accSay('acc.resetSent', false); // don't tell who has an account
    else accSay(ACC_ERR[code] || 'com.err', true);
  }
}

/* Me → Settings: who is signed in, and a way out */
function renderAccPanel() {
  const email = backend.kind() === 'firebase' ? backend.account.email() : '';
  $('#acPanel').hidden = !email;
  if (email) $('#acWho').textContent = t('acc.as', { email });
}
async function accOut() {
  $('#acOut').disabled = true;
  try { await backend.account.signOut(); } catch (e) { /* the phone forgets the account anyway */ }
  window.location.replace('#community');
  window.location.reload();
}

onInit(() => {
  $('#acForm').addEventListener('submit', accSubmit);
  $('#acMode').addEventListener('click', e => {
    const b = e.target.closest('[data-m]');
    if (!b || acc.busy) return;
    acc.mode = b.dataset.m; acc.msg = '';
    renderAccount();
  });
  $('#acForgot').addEventListener('click', accForgot);
  $('#acOut').addEventListener('click', accOut);
});
