/* Doctors and moderation: a doctor asks for the verified badge; the owner approves requests,
   looks at reported posts, hides posts and blocks people. */
page('doctors', { tab: 'me', parent: 'me', title: 'dr.ask', render: () => renderDoctors() });
page('mod', { tab: 'me', parent: 'me', title: 'mod.title', ok: () => com.owner, render: () => renderMod(com.feed) });

function renderDoctors() {
  const ready = com.st === 'ready', canW = ready && !com.ro, isDr = !!com.mod.doctors[com.me];
  $('#drPanel').hidden = !canW && !isDr;
  $('#drForm').hidden = isDr || !!com.myApp;
  $('#drSub').hidden = isDr || !!com.myApp;
  $('#drState').hidden = !(isDr || com.myApp);
  $('#drState').textContent = isDr ? t('dr.ok') : com.myApp ? t('dr.pending') : '';
  const ids = Object.keys(com.mod.doctors).filter(u => com.people[u]);
  $('#drList').innerHTML = !ready ? `<p class="muted">${esc(t(com.st === 'off' ? 'com.off' : 'com.loading'))}</p>` : ids.length ? ids.map(u => personRow(u, com.mod.doctors[u].spec)).join('') : `<p class="muted">${esc(t('mod.none'))}</p>`;
}
function renderMod(feed) {
  const none = `<p class="muted">${esc(t('mod.none'))}</p>`;
  const apps = Object.entries(com.apps).filter(([uid]) => !com.mod.doctors[uid]);
  $('#modReq').innerHTML = apps.length ? apps.map(([uid, a]) => `<div class="modI"><b dir="auto">${esc(a.name)}</b><p class="muted" dir="auto">${esc([a.spec, a.country].filter(Boolean).join(' · '))}</p><p dir="auto">${esc(t('dr.reg'))}: ${esc(a.reg)}</p><div class="btns"><button class="btn" type="button" data-approve="${esc(uid)}">${esc(t('mod.approve'))}</button><button class="btn ghost" type="button" data-reject="${esc(uid)}">${esc(t('mod.reject'))}</button></div></div>`).join('') : none;
  const count = {};
  for (const keys of Object.values(com.reps)) for (const k of keys) count[k] = (count[k] || 0) + 1;
  const items = {};
  for (const p of feed) { items[p.key] = p; for (const r of p.replies) items[r.key] = r; }
  const rep = Object.entries(count).filter(([k]) => items[k]).sort((a, b) => b[1] - a[1]);
  $('#modRep').innerHTML = rep.length ? rep.map(([k, n]) => { const x = items[k]; return `<div class="modI"><span class="cmWho">${avatar(x.uid, x.nick)}<b dir="auto">${esc(x.nick || '…')}</b><span class="muted">${FLAG_I.replace('<svg ', '<svg width="16" height="16" ')} ${fmtInt(n)}</span></span><p dir="auto">${esc(x.text.slice(0, 300))}</p><div class="btns"><button class="btn ghost" type="button" data-hide="${esc(k)}">${esc(t('mod.hide'))}</button>${x.uid === com.me ? '' : `<button class="btn danger" type="button" data-ban="${esc(x.uid)}">${esc(t('mod.ban'))}</button>`}</div></div>`; }).join('') : none;
  const drs = Object.entries(com.mod.doctors);
  $('#modDr').innerHTML = drs.length ? drs.map(([uid, d]) => `<div class="modI"><b dir="auto">${esc(d.name)}</b><p class="muted" dir="auto">${esc(d.spec)}</p><div class="btns"><button class="btn ghost" type="button" data-revoke="${esc(uid)}">${esc(t('mod.revoke'))}</button></div></div>`).join('') : none;
}

onInit(() => {
  $('#drForm').addEventListener('submit', async e => {
    e.preventDefault();
    const ids = ['drName', 'drSpec', 'drCountry', 'drReg'];
    const v = { name: $('#drName').value, spec: $('#drSpec').value, country: $('#drCountry').value, reg: $('#drReg').value, at: Date.now() };
    const empty = ids.find(id => !cleanText($('#' + id).value, 80));
    ids.forEach(id => $('#' + id).setAttribute('aria-invalid', String(id === empty)));
    const a = C.cleanApply(v);
    if (empty || !a) { $('#' + (empty || 'drName')).focus(); return; }
    try {
      await com.db.doc('apply/' + com.me).set(a);
      com.myApp = a;
      toast(t('dr.pending'));
      renderCom();
    } catch (err) { if (refused(err)) { com.ro = true; renderCom(); } toast(t(refused(err) ? 'com.readOnly' : 'com.err')); }
  });
  $('#modPanel').addEventListener('click', e => {
    const b = e.target.closest('[data-approve],[data-reject],[data-hide],[data-ban],[data-revoke]');
    if (!b) return;
    const d = b.dataset;
    if (d.approve) {
      const a = com.apps[d.approve];
      if (!a) return;
      writeMod(m => { m.doctors[d.approve] = { name: a.name, spec: a.spec }; return m; }).then(ok => { if (ok) com.db.doc('apply/' + d.approve).delete().catch(() => {}); });
    } else if (d.reject) com.db.doc('apply/' + d.reject).delete().catch(() => toast(t('com.err')));
    else if (d.hide) writeMod(m => { if (!m.hidden.includes(d.hide)) m.hidden.push(d.hide); return m; });
    else if (d.ban) writeMod(m => { if (!m.banned.includes(d.ban)) m.banned.push(d.ban); return m; });
    else if (d.revoke) writeMod(m => { delete m.doctors[d.revoke]; return m; });
  });
});
