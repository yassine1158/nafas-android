/* Today page: smoke-free dial, daily promise, word of the day, shortcuts. */
/* daily promise on Today: hold 1.2 s, once a day */
const setPledge = f => $('#pledgeBtn').style.setProperty('--p', f.toFixed(3));
const pledgeHold = holdable($('#pledgeBtn'), 1200, setPledge, () => { addEvent('pledge'); buzz([20, 40, 70]); });
function renderPledge() {
  const ps = C.pledgeStreak(state.events, Date.now());
  if (!ps.today && pledgeHold.locked) pledgeHold.reset();
  $('#pledgeBtn').hidden = ps.today;
  $('#pledgeOk').hidden = !ps.today;
  $('#pledgeS').textContent = ps.streak > (ps.today ? 1 : 0) ? t('pledge.streak', { n: fmtInt(ps.streak) }) : '';
}

const CIRC = 2 * Math.PI * 136;
function renderHome() {
  const p = state.profile, s = stats();
  $('#ringOn').hidden = !s.started;
  $('#countdown').hidden = s.started;
  const nm = C.nextMilestone(s.elapsedMs);
  const prog = s.started ? (nm ? nm.progress : 1) : 0;
  $('#arc').style.strokeDashoffset = String(CIRC * (1 - prog));
  const a = prog * 2 * Math.PI - Math.PI / 2;
  $('#tip').setAttribute('cx', (150 + 136 * Math.cos(a)).toFixed(1));
  $('#tip').setAttribute('cy', (150 + 136 * Math.sin(a)).toFixed(1));
  $('#tip').style.display = prog > 0.01 && prog < 0.995 ? '' : 'none';
  if (s.started) {
    $('#ringDays').textContent = fmtInt(s.d);
    $('#ringUnit').textContent = I.dayWord(lang, s.d);
    $('#hh').textContent = s.h; $('#mm').textContent = pad(s.m); $('#ss').textContent = pad(s.s);
  } else {
    $('#cdV').textContent = fmtDur(s.msToStart);
  }
  const nx = $('#next');
  if (nm && s.started) nx.innerHTML = `<p class="nextT">${esc(t('home.next', { time: fmtDur(nm.remainingMs) }))}</p><p class="nextD">${esc(t('ms.' + nm.id + '.t'))}</p>`;
  else if (s.started) nx.innerHTML = `<p class="nextT">${esc(t('home.allDone'))}</p>`;
  else nx.innerHTML = `<p class="nextD">${esc(t('ms.m20.t'))}</p>`;
  $('#beads').innerHTML = C.milestones(s.elapsedMs).map(m => `<span class="bead${m.done ? ' done' : nm && nm.id === m.id && s.started ? ' now' : ''}" title="${esc(t('ms.' + m.id))}"></span>`).join('');
  $('#since').textContent = t('home.since', { date: new Intl.DateTimeFormat(loc(), { dateStyle: 'medium', timeStyle: 'short' }).format(p.quitAt) });
  $('#avoided').textContent = fmtInt(s.cigsAvoided);
  $('#resisted').textContent = fmtInt(s.resisted);
  $('#streak').textContent = fmtSpan(s.cleanMs);
  const rs = p.reasons || [];
  $('#reasonsPanel').hidden = !rs.length;
  $('#reasonsHome').innerHTML = rs.map(r => `<span class="chip">${esc(reasonText(r))}</span>`).join('');
  $('#motivT').textContent = t('motiv.' + ((s.started ? s.d : 0) % 20 + 1));
  renderPledge();
  // shortcuts to the other pages, each with its headline number
  $('#tMoney').textContent = money(s.money);
  $('#tRec').textContent = pct(C.recovery(s.elapsedMs).fraction);
  $('#tDays').textContent = fmtSpan(s.cleanMs);
  const bs = C.badges(s);
  $('#tBadges').textContent = iso(fmtInt(bs.filter(b => b.earned).length) + ' / ' + fmtInt(bs.length));
}

page('home', { render: renderHome, tick: renderHome });
