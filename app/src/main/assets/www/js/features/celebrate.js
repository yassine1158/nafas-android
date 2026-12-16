/* Celebrations when a milestone or badge is reached. */
/* ---------- celebrations: a new milestone or badge since last seen ---------- */
let partyOpen = false;
function checkUnlocks() {
  if (!state.profile || partyOpen || $('#app').hidden || !$('#sos').hidden || document.querySelector('dialog[open]')) return;
  const ids = C.unlocked(stats()), seen = Array.isArray(state.profile.seen) ? state.profile.seen : [];
  const fresh = ids.filter(id => !seen.includes(id));
  if (!fresh.length) return;
  const id = fresh[fresh.length - 1], b = C.BADGES.find(x => x.id === id);
  const more = fresh.length > 1 ? t('home.more', { n: fresh.length - 1 }) : '';
  if (b) openParty(t('party.title'), t('bd.' + id), '', more, medal({ ...b, earned: true }));
  else openParty(t('party.title'), t('ms.' + id), t('ms.' + id + '.t'), more, RING);
  touchProfile({ seen: ids });
}
function openParty(title, big, sub, more, art) {
  partyOpen = true;
  $('#partyArt').innerHTML = art;
  $('#partyT').textContent = title;
  $('#partyBig').textContent = big; $('#partyBig').hidden = !big;
  $('#partyS').textContent = sub; $('#partyS').hidden = !sub;
  $('#partyMore').textContent = more; $('#partyMore').hidden = !more;
  const cols = ['#9fe4ff', '#ffffff', '#5b8cff', '#ffd84d', '#ff7262'];
  $('#confetti').innerHTML = reduced() ? '' : Array.from({ length: 64 }, (_, i) => `<i style="left:${(Math.random() * 100).toFixed(1)}%;background:${cols[i % cols.length]};animation-duration:${(2.4 + Math.random() * 2.2).toFixed(2)}s;animation-delay:${(Math.random() * .7).toFixed(2)}s"></i>`).join('');
  $('#party').hidden = false;
  fitText();
  document.body.style.overflow = 'hidden';
  buzz([20, 40, 70]);
  $('#partyGo').focus({ preventScroll: true });
}
function closeParty() {
  $('#party').hidden = true; partyOpen = false; $('#confetti').innerHTML = '';
  document.body.style.overflow = '';
}

// Money saved one year after quitting: what is saved so far plus the rest of the year at the usual rate.

onInit(() => {
  $('#partyGo').addEventListener('click', closeParty);
});
