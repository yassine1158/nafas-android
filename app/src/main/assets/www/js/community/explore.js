/* Explore: search people by name, suggestions to follow, and a grid of every post. */
page('explore', { group: 'com', bar: true, render: () => renderExplore() });

// A square thumbnail of a post: its photo, or the start of its text on its colour.
const tileHtml = p => p.img
  ? `<button class="tileP" type="button" data-opost="${esc(p.key)}" aria-label="${esc(who(p).name)}"><img alt="" src="${esc(imgUrl(p.img))}" loading="lazy"></button>`
  : `<button class="tileP${p.doctor ? ' drM' : ''}" type="button" data-opost="${esc(p.key)}" style="${p.doctor ? '' : 'background:' + bgOf(p)}"><span dir="auto">${esc(p.text.slice(0, 120))}</span></button>`;

function renderExplore() {
  if (com.st !== 'ready') { $('#exPeople').innerHTML = `<p class="muted">${esc(t(com.st === 'off' ? 'com.off' : 'com.loading'))}</p>`; $('#exGrid').innerHTML = ''; return; }
  const q = fold($('#exQ').value.trim());
  let ids;
  if (q) {
    ids = Object.values(com.people).filter(p => p.uid !== com.me && (fold(p.name || '').includes(q) || fold(p.nick || '').includes(q) || fold(p.bio || '').includes(q))).map(p => p.uid).slice(0, 40);
  } else {
    // suggestions: doctors and the most followed people you don't follow yet
    const fol = new Set(myFollow());
    ids = Object.values(com.people).filter(p => p.uid !== com.me && !fol.has(p.uid) && p.nick)
      .sort((a, b) => (!!b.doctor - !!a.doctor) || (b.followers.length - a.followers.length) || (b.last - a.last)).slice(0, 6).map(p => p.uid);
  }
  $('#exPeople').innerHTML = ids.map(uid => personRow(uid)).join('');
  $('#exNone').hidden = !q || ids.length > 0;
  $('#exGrid').hidden = !!q;
  if (!q) $('#exGrid').innerHTML = com.feed.slice(0, 90).map(tileHtml).join('');
}

onInit(() => {
  $('#exQ').addEventListener('input', renderExplore);
});
