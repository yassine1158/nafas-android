/* Health page: lungs, recovery milestones; withdrawal symptoms page. */
page('health', { render: () => renderHealth(), tick: n => { if (n % 15 === 0) renderHealth(); } });
page('symptoms', { tab: 'health', parent: 'health', title: 'sym.title' });

function renderHealth() {
  const s = stats();
  const nm = C.nextMilestone(s.elapsedMs);
  const r = C.recovery(s.elapsedMs);
  $('#recN').textContent = pct(r.fraction);
  $('#recOf').textContent = t('prog.earned', { n: r.done, total: r.total });
  $('#recBar').style.width = (r.fraction * 100).toFixed(1) + '%';
  $('#recNext').textContent = nm ? t('home.next', { time: fmtDur(nm.remainingMs + (s.started ? 0 : s.msToStart)) }) : t('home.allDone');
  const top = 44, bot = 178, y = bot - (bot - top) * r.fraction;
  $('#lungFill').setAttribute('d', `M0 ${y.toFixed(1)}Q50 ${(y - 5).toFixed(1)} 100 ${y.toFixed(1)}T200 ${y.toFixed(1)}V190H0Z`);
  $('#msList').innerHTML = C.milestones(s.elapsedMs).map(m => {
    const now = nm && nm.id === m.id;
    const st = m.done ? t('health.done') : t('health.in', { time: fmtDur(m.min * C.MIN - s.elapsedMs + (s.started ? 0 : s.msToStart)) });
    const c = 2 * Math.PI * 19;
    const node = m.done ? CHECK : now ? `<svg viewBox="0 0 44 44" aria-hidden="true"><circle cx="22" cy="22" r="19" fill="var(--bg)" stroke="var(--soft)" stroke-width="4"/><circle cx="22" cy="22" r="19" fill="none" stroke="var(--teal2)" stroke-width="4" stroke-linecap="round" stroke-dasharray="${(c * Math.max(.02, nm.progress)).toFixed(1)} ${c.toFixed(1)}" transform="rotate(-90 22 22)"/></svg><span style="position:relative">${Math.floor(nm.progress * 100)}%</span>` : '';
    return `<li class="${m.done ? 'done' : now ? 'now' : ''}"><div class="node">${node}</div><div class="tlc"><div class="tlh"><h3>${esc(t('ms.' + m.id))}</h3><span class="st">${esc(st)}</span></div><p>${esc(t('ms.' + m.id + '.t'))}</p>${m.done ? '' : `<div class="bar"><i style="width:${(m.progress * 100).toFixed(1)}%"></i></div>`}<p class="src">${esc(t('health.src', { src: m.src }))}</p></div></li>`;
  }).join('');
}
