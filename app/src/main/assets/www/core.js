/* Nafas core: pure logic, no DOM. Works in the browser (window.NafasCore) and in Node (module.exports). */
(function (root) {
  'use strict';
  const MIN = 6e4, HOUR = 36e5, DAY = 864e5;

  // Health milestones, minutes after the last cigarette. Sources: WHO, NHS.
  const MILESTONES = [
    { id: 'm20', min: 20, src: 'WHO' },
    { id: 'h12', min: 720, src: 'WHO' },
    { id: 'h48', min: 2880, src: 'NHS' },
    { id: 'h72', min: 4320, src: 'NHS' },
    { id: 'w2', min: 20160, src: 'WHO' },
    { id: 'mo3', min: 129600, src: 'WHO' },
    { id: 'mo9', min: 388800, src: 'WHO' },
    { id: 'y1', min: 525600, src: 'WHO' },
    { id: 'y5', min: 2628000, src: 'WHO' },
    { id: 'y10', min: 5256000, src: 'WHO' },
    { id: 'y15', min: 7884000, src: 'WHO' },
  ];

  const BADGES = []
    .concat([1, 3, 7, 14, 30, 90, 180, 365].map(n => ({ id: 'd' + n, kind: 'days', n })))
    .concat([100, 500, 1000, 5000].map(n => ({ id: 'c' + n, kind: 'cigs', n })))
    .concat([1, 10, 50].map(n => ({ id: 'r' + n, kind: 'resisted', n })));

  const EVENT_TYPES = ['craving', 'slip', 'restart', 'pledge', 'move'];

  // Sport corner: no-equipment routines as [exercise, seconds].
  const EXERCISES = ['jacks', 'march', 'squat', 'wallpush', 'arms', 'opener', 'side', 'box', 'shoulders', 'knees'];
  const ROUTINES = {
    craving: [['jacks', 30], ['march', 30], ['squat', 30], ['wallpush', 30], ['opener', 30], ['box', 30]],
    lungs: [['arms', 30], ['opener', 40], ['side', 40], ['box', 60], ['shoulders', 30], ['box', 40]],
    anywhere: [['shoulders', 30], ['arms', 20], ['side', 30], ['knees', 20], ['box', 20]],
    morning: [['march', 40], ['arms', 30], ['squat', 40], ['knees', 40], ['wallpush', 40], ['side', 40], ['opener', 40], ['box', 30]],
  };
  const routineSec = id => (ROUTINES[id] || []).reduce((a, x) => a + x[1], 0);
  // Games corner. Chemicals in cigarette smoke and where else they are found (American Lung Association).
  const CHEMS = ['ammonia', 'arsenic', 'cadmium', 'formaldehyde', 'acetone', 'co', 'butane', 'naphthalene', 'tar', 'nicotine', 'benzene', 'hexamine', 'methanol', 'toluene', 'acetic'];
  // Smoking myths and facts: [id, true?]. Sources: WHO, NHS.
  const MYTHS = [['light', false], ['stress', false], ['late', false], ['shisha', false], ['secondhand', true], ['craving', false], ['weight', false], ['heal', true], ['ecig', false], ['filter', false], ['few', false], ['taste', true], ['help', true], ['cough', true]];
  const QUIZ_LEN = 10, QUIZ_SEC = 15;
  const TRIGGERS = ['coffee', 'meal', 'stress', 'alcohol', 'friends', 'bored', 'driving', 'morning'];
  // Minutes of life lost per cigarette (UCL 2024, Journal of Addiction): 17 for men, 22 for women, about 20 overall.
  const LIFE_MIN_PER_CIG = 20;

  // Every ISO 4217 currency in circulation (2025), so any country can be picked.
  const CURRENCIES = ('AED AFN ALL AMD AOA ARS AUD AWG AZN BAM BBD BDT BGN BHD BIF BMD BND BOB BRL BSD BTN BWP BYN BZD ' +
    'CAD CDF CHF CLP CNY COP CRC CUP CVE CZK DJF DKK DOP DZD EGP ERN ETB EUR FJD FKP GBP GEL GHS GIP GMD GNF GTQ GYD ' +
    'HKD HNL HTG HUF IDR ILS INR IQD IRR ISK JMD JOD JPY KES KGS KHR KMF KPW KRW KWD KYD KZT LAK LBP LKR LRD LSL LYD ' +
    'MAD MDL MGA MKD MMK MNT MOP MRU MUR MVR MWK MXN MYR MZN NAD NGN NIO NOK NPR NZD OMR PAB PEN PGK PHP PKR PLN PYG ' +
    'QAR RON RSD RUB RWF SAR SBD SCR SDG SEK SGD SHP SLE SOS SRD SSP STN SVC SYP SZL THB TJS TMT TND TOP TRY TTD TWD ' +
    'TZS UAH UGX USD UYU UZS VES VND VUV WST XAF XCD XCG XOF XPF YER ZAR ZMW ZWG').split(' ');
  const LANGS = ['aeb', 'ar', 'en', 'fr', 'es', 'de', 'it', 'tr', 'pt', 'aeb-latn'];

  const EURO = 'AT BE CY DE EE ES FI FR GR HR IE IT LT LU LV MT NL PT SK SI'.split(' ');
  const CUR = {
    TN: 'TND', DZ: 'DZD', MA: 'MAD', LY: 'LYD', EG: 'EGP', SA: 'SAR', AE: 'AED', QA: 'QAR', KW: 'KWD', BH: 'BHD',
    OM: 'OMR', JO: 'JOD', LB: 'LBP', IQ: 'IQD', SY: 'SYP', TR: 'TRY', IR: 'IRR', AF: 'AFN', IL: 'ILS',
    US: 'USD', CA: 'CAD', MX: 'MXN', BR: 'BRL', AR: 'ARS', CL: 'CLP', CO: 'COP', PE: 'PEN',
    GB: 'GBP', CH: 'CHF', NO: 'NOK', SE: 'SEK', DK: 'DKK', PL: 'PLN', CZ: 'CZK', HU: 'HUF', RO: 'RON',
    BG: 'BGN', RU: 'RUB', UA: 'UAH', RS: 'RSD', IN: 'INR', PK: 'PKR', BD: 'BDT', LK: 'LKR', ID: 'IDR',
    MY: 'MYR', SG: 'SGD', TH: 'THB', VN: 'VND', PH: 'PHP', CN: 'CNY', HK: 'HKD', TW: 'TWD', JP: 'JPY',
    KR: 'KRW', AU: 'AUD', NZ: 'NZD', ZA: 'ZAR', NG: 'NGN', KE: 'KES', GH: 'GHS', ET: 'ETB', SD: 'SDG',
    MR: 'MRU', SN: 'XOF', CI: 'XOF', ML: 'XOF', BF: 'XOF', NE: 'XOF', TG: 'XOF', BJ: 'XOF',
    CM: 'XAF', GA: 'XAF', CG: 'XAF', TD: 'XAF', CF: 'XAF', GQ: 'XAF', GW: 'XOF',
    YE: 'YER', PS: 'ILS', SO: 'SOS', DJ: 'DJF', KM: 'KMF', TZ: 'TZS', UG: 'UGX', RW: 'RWF', AO: 'AOA', MZ: 'MZN',
    ZM: 'ZMW', ZW: 'ZWG', BW: 'BWP', NA: 'NAD', MG: 'MGA', MU: 'MUR', CD: 'CDF', GN: 'GNF', SL: 'SLE', LR: 'LRD',
    GM: 'GMD', CV: 'CVE', BI: 'BIF', ER: 'ERN', SS: 'SSP', MW: 'MWK', LS: 'LSL', SZ: 'SZL', ST: 'STN', SC: 'SCR',
    KZ: 'KZT', UZ: 'UZS', KG: 'KGS', TJ: 'TJS', TM: 'TMT', AZ: 'AZN', AM: 'AMD', GE: 'GEL', BY: 'BYN', MD: 'MDL',
    AL: 'ALL', MK: 'MKD', BA: 'BAM', IS: 'ISK', NP: 'NPR', BT: 'BTN', MV: 'MVR', MM: 'MMK', KH: 'KHR', LA: 'LAK',
    MN: 'MNT', MO: 'MOP', BN: 'BND', KP: 'KPW', PG: 'PGK', FJ: 'FJD', WS: 'WST', TO: 'TOP', VU: 'VUV', SB: 'SBD',
    VE: 'VES', BO: 'BOB', PY: 'PYG', UY: 'UYU', EC: 'USD', SV: 'USD', PA: 'PAB', CR: 'CRC', NI: 'NIO', HN: 'HNL',
    GT: 'GTQ', BZ: 'BZD', DO: 'DOP', HT: 'HTG', JM: 'JMD', CU: 'CUP', TT: 'TTD', BB: 'BBD', BS: 'BSD', GY: 'GYD',
    SR: 'SRD', PR: 'USD', ME: 'EUR', XK: 'EUR', AD: 'EUR', MC: 'EUR', SM: 'EUR', VA: 'EUR', LI: 'CHF',
  };

  const num = v => typeof v === 'number' && Number.isFinite(v);

  function computeStats(p, events, now) {
    const started = now >= p.quitAt;
    const elapsedMs = started ? now - p.quitAt : 0;
    let slips = 0, slipCigs = 0, resisted = 0, lastSlip = p.quitAt;
    for (const e of events || []) {
      if (!(e.at >= p.quitAt)) continue;
      if (e.type === 'slip') { slips++; slipCigs += num(e.count) && e.count > 0 ? e.count : 1; if (e.at > lastSlip && e.at <= now) lastSlip = e.at; }
      else if (e.type === 'craving') resisted++;
    }
    const cigsAvoided = Math.max(0, (elapsedMs / DAY) * p.perDay - slipCigs);
    const money = cigsAvoided * (p.packPrice / p.perPack);
    return {
      started, msToStart: started ? 0 : p.quitAt - now, elapsedMs,
      d: Math.floor(elapsedMs / DAY), h: Math.floor((elapsedMs % DAY) / HOUR),
      m: Math.floor((elapsedMs % HOUR) / MIN), s: Math.floor((elapsedMs % MIN) / 1000),
      cigsAvoided, money, slips, slipCigs, resisted, cleanMs: started ? now - lastSlip : 0,
    };
  }

  // Share of the first-year milestones (20 min ... 1 year) passed, counting the current one partly.
  function recovery(elapsedMs) {
    const firstYear = MILESTONES.filter(m => m.min <= 525600);
    const total = firstYear.length;
    let done = 0, prev = 0, part = 0;
    for (const m of firstYear) {
      const end = m.min * MIN;
      if (elapsedMs >= end) { done++; prev = end; continue; }
      part = Math.max(0, (elapsedMs - prev) / (end - prev));
      break;
    }
    return { done, total, fraction: done === total ? 1 : (done + part) / total };
  }

  // Weeks (Monday first) ending with the current week; each day: before | clean | slip | future.
  function calendar(p, events, now, weeks = 12) {
    const t = new Date(now);
    const today = new Date(t.getFullYear(), t.getMonth(), t.getDate());
    const monday = new Date(today.getFullYear(), today.getMonth(), today.getDate() - ((today.getDay() + 6) % 7));
    const q = new Date(p.quitAt);
    const quitDay = new Date(q.getFullYear(), q.getMonth(), q.getDate()).getTime();
    const slipDays = new Set((events || []).filter(e => e.type === 'slip' && e.at >= p.quitAt).map(e => dayKey(e.at)));
    const todayKey = dayKey(today.getTime());
    const out = [];
    for (let w = weeks - 1; w >= 0; w--) {
      const week = [];
      for (let d = 0; d < 7; d++) {
        const date = new Date(monday.getFullYear(), monday.getMonth(), monday.getDate() - w * 7 + d);
        const key = dayKey(date.getTime());
        const state = date > today ? 'future' : date.getTime() < quitDay ? 'before' : slipDays.has(key) ? 'slip' : 'clean';
        week.push({ key, date, state, today: key === todayKey });
      }
      out.push(week);
    }
    return out;
  }

  function milestones(elapsedMs) {
    return MILESTONES.map(m => {
      const progress = Math.min(1, Math.max(0, elapsedMs / (m.min * MIN)));
      return { ...m, progress, done: progress >= 1 };
    });
  }

  // Progress inside the current segment (from the previous milestone to the next one).
  function nextMilestone(elapsedMs) {
    let prev = 0;
    for (const m of MILESTONES) {
      const end = m.min * MIN;
      if (elapsedMs < end) {
        return { ...m, prevMin: prev / MIN, progress: Math.max(0, (elapsedMs - prev) / (end - prev)), remainingMs: end - elapsedMs };
      }
      prev = end;
    }
    return null;
  }

  function badges(stats) {
    const val = { days: stats.d, cigs: stats.cigsAvoided, resisted: stats.resisted };
    return BADGES.map(b => ({ ...b, earned: val[b.kind] >= b.n, progress: Math.min(1, val[b.kind] / b.n) }));
  }

  const pad = n => String(n).padStart(2, '0');
  const dayKey = t => { const d = new Date(t); return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()); };

  function dailySeries(events, now, days = 14) {
    const t = new Date(now), out = [], idx = {};
    for (let i = days - 1; i >= 0; i--) {
      const date = new Date(t.getFullYear(), t.getMonth(), t.getDate() - i);
      const row = { key: dayKey(date.getTime()), date, resisted: 0, slips: 0 };
      idx[row.key] = row; out.push(row);
    }
    for (const e of events || []) {
      const row = idx[dayKey(e.at)];
      if (!row) continue;
      if (e.type === 'craving') row.resisted++;
      else if (e.type === 'slip') row.slips++;
    }
    return out;
  }

  function mergeState(local, remote) {
    const lp = local && local.profile, rp = remote && remote.profile;
    const profile = lp && rp ? ((rp.updatedAt || 0) > (lp.updatedAt || 0) ? rp : lp) : (lp || rp || null);
    const map = new Map();
    for (const e of (local && local.events) || []) map.set(e.id, e);
    for (const e of (remote && remote.events) || []) if (!map.has(e.id)) map.set(e.id, e);
    const events = [...map.values()].sort((a, b) => a.at - b.at);
    return { profile, events };
  }

  function detectLang(langs) {
    for (const l of langs || []) {
      const p = String(l).toLowerCase();
      if (p.startsWith('aeb') || p === 'ar-tn') return 'aeb';
      if (p.startsWith('ar')) return 'ar';
      for (const c of ['en', 'fr', 'es', 'de', 'it', 'tr', 'pt']) if (p === c || p.startsWith(c + '-')) return c;
    }
    return 'en';
  }

  function guessCurrency(langs) {
    for (const l of langs || []) {
      const m = String(l).toUpperCase().split(/[-_]/).slice(1).find(x => /^[A-Z]{2}$/.test(x));
      if (!m) continue;
      if (EURO.includes(m)) return 'EUR';
      if (CUR[m]) return CUR[m];
    }
    return 'USD';
  }

  function formatMoney(amount, currency, locale) {
    try {
      return new Intl.NumberFormat(locale, { style: 'currency', currency, currencyDisplay: 'narrowSymbol' }).format(amount);
    } catch (e) {
      try { return new Intl.NumberFormat(locale, { maximumFractionDigits: 2 }).format(amount) + ' ' + currency; }
      catch (e2) { return amount.toFixed(2) + ' ' + currency; }
    }
  }

  // "7,5" → 7.5, "7.500" → 7.5, "1 200" → 1200. A comma is always a decimal mark.
  function parseNum(v) {
    if (typeof v === 'number') return v;
    let s = String(v == null ? '' : v).replace(/[\s  ']/g, '').replace(/,/g, '.');
    if (!s) return NaN;
    const parts = s.split('.');
    if (parts.length > 2) s = parts.slice(0, -1).join('') + '.' + parts[parts.length - 1];
    return /^-?\d*\.?\d+$/.test(s) || /^-?\d+\.$/.test(s) ? Number(s) : NaN;
  }

  function validateProfile(p) {
    const bad = [];
    const inRange = (v, lo, hi) => num(v) && v >= lo && v <= hi;
    if (!p || !num(p.quitAt)) bad.push('quitAt');
    if (!p || !inRange(p.perDay, 1, 200)) bad.push('perDay');
    if (!p || !inRange(p.perPack, 1, 100)) bad.push('perPack');
    if (!p || !inRange(p.packPrice, 0, 1e6)) bad.push('packPrice');
    if (!p || typeof p.currency !== 'string' || !/^[A-Z]{3}$/.test(p.currency)) bad.push('currency');
    return bad;
  }

  function cleanProfile(p) {
    return {
      quitAt: p.quitAt, perDay: p.perDay, perPack: p.perPack, packPrice: p.packPrice, currency: p.currency,
      lang: LANGS.includes(p.lang) ? p.lang : undefined,
      reasons: Array.isArray(p.reasons) ? p.reasons.filter(r => typeof r === 'string').slice(0, 20).map(r => r.slice(0, 200)) : [],
      updatedAt: num(p.updatedAt) ? p.updatedAt : Date.now(),
      seen: Array.isArray(p.seen) ? p.seen.filter(x => typeof x === 'string' && x.length <= 8).slice(0, 100) : [],
      goal: p.goal && typeof p.goal.name === 'string' && p.goal.name.trim() && num(p.goal.price) && p.goal.price > 0 && p.goal.price <= 1e9
        ? { name: p.goal.name.trim().slice(0, 60), price: p.goal.price } : null,
    };
  }

  // Ids of every milestone reached and badge earned (they share one namespace).
  function unlocked(stats) {
    return milestones(stats.elapsedMs).filter(m => m.done).map(m => m.id)
      .concat(badges(stats).filter(b => b.earned).map(b => b.id));
  }

  function goalStatus(goal, stats, p, now) {
    const rate = p.perDay * p.packPrice / p.perPack;
    const remaining = Math.max(0, goal.price - stats.money);
    const etaDays = rate > 0 ? remaining / rate : null;
    return {
      fraction: Math.min(1, stats.money / goal.price), remaining, reached: stats.money >= goal.price,
      etaAt: etaDays == null ? null : Math.max(now, p.quitAt) + etaDays * DAY,
    };
  }

  // Cravings and slips since quitting, grouped by what set them off (most first).
  function triggerStats(events, quitAt) {
    const by = {};
    for (const e of events || []) {
      if (!(e.at >= quitAt) || !TRIGGERS.includes(e.trigger) || (e.type !== 'craving' && e.type !== 'slip')) continue;
      const r = by[e.trigger] || (by[e.trigger] = { id: e.trigger, cravings: 0, slips: 0, total: 0 });
      if (e.type === 'craving') r.cravings++; else r.slips++;
      r.total++;
    }
    return Object.values(by).sort((a, b) => b.total - a.total || TRIGGERS.indexOf(a.id) - TRIGGERS.indexOf(b.id));
  }

  // Cravings and slips since quitting by local hour of day (24 counts).
  function hourStats(events, quitAt) {
    const out = new Array(24).fill(0);
    for (const e of events || []) {
      if (!(e.at >= quitAt) || (e.type !== 'craving' && e.type !== 'slip')) continue;
      out[new Date(e.at).getHours()]++;
    }
    return out;
  }

  // Daily pledge: made today? and how many days in a row (ending today, or yesterday if not yet today).
  function pledgeStreak(events, now) {
    const days = new Set((events || []).filter(e => e.type === 'pledge' && e.at <= now).map(e => dayKey(e.at)));
    const t = new Date(now);
    const key = i => dayKey(new Date(t.getFullYear(), t.getMonth(), t.getDate() - i).getTime());
    const today = days.has(key(0));
    let streak = 0;
    for (let i = today ? 0 : 1; days.has(key(i)); i++) streak++;
    return { today, streak };
  }

  // Minutes of life won back by the cigarettes not smoked.
  const lifeMin = stats => Math.max(0, stats.cigsAvoided) * LIFE_MIN_PER_CIG;
  // Days of life a year of smoking costs at this many cigarettes a day.
  const lifeLostDays = perDay => perDay * 365 * LIFE_MIN_PER_CIG / 1440;

  function cleanEvent(e) {
    if (!e || typeof e.id !== 'string' || !EVENT_TYPES.includes(e.type) || !num(e.at)) return null;
    const out = { id: e.id.slice(0, 40), type: e.type, at: e.at };
    if (e.type === 'slip') out.count = num(e.count) && e.count >= 1 && e.count <= 200 ? Math.round(e.count) : 1;
    if ((e.type === 'slip' || e.type === 'craving') && TRIGGERS.includes(e.trigger)) out.trigger = e.trigger;
    if (e.type === 'move') { if (!ROUTINES[e.kind]) return null; out.kind = e.kind; }
    return out;
  }

  function parseImport(text) {
    let d;
    try { d = JSON.parse(text); } catch (e) { return { ok: false }; }
    if (!d || typeof d !== 'object' || !d.profile || typeof d.profile !== 'object' || !Array.isArray(d.events)) return { ok: false };
    if (validateProfile(d.profile).length) return { ok: false };
    return { ok: true, data: { profile: cleanProfile(d.profile), events: d.events.map(cleanEvent).filter(Boolean) } };
  }

  /* ---------- community: one shared doc per person (feed/<id>), only they write it ---------- */
  const LIM = { nick: 24, post: 600, reply: 300, posts: 25, replies: 60, hearts: 300, bio: 150, stories: 15, story: 200, follow: 500, msg: 500, out: 200 };
  // A story stays up for a day; a text story picks one of these backgrounds.
  const STORY_MS = DAY, BGS = 6;
  // Uploaded pictures are referred to by their asset id.
  const assetOk = v => typeof v === 'string' && v !== '.' && v !== '..' && /^[A-Za-z0-9_.-]{1,200}$/.test(v);
  const b64Ok = (v, n) => typeof v === 'string' && v.length <= n && /^[A-Za-z0-9+/=_-]+$/.test(v);
  const MOODS = ['proud', 'hard', 'tip', 'question'];
  const str = (v, n) => typeof v === 'string' ? v.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g, '').trim().slice(0, n) : '';
  // Account ids are opaque: allow any path-safe text. A key is "<account id>:<item id>"; the item id never holds ':'.
  const pidOk = v => typeof v === 'string' && /^[A-Za-z0-9_-]{1,40}$/.test(v);
  const idOk = v => typeof v === 'string' && v !== '.' && v !== '..' && /^[A-Za-z0-9_.~:@+-]{1,200}$/.test(v);
  const keyOk = v => { if (typeof v !== 'string') return false; const i = v.lastIndexOf(':'); return i > 0 && idOk(v.slice(0, i)) && pidOk(v.slice(i + 1)); };

  // Anything read from another person is untrusted: keep only well-formed fields, cut to size.
  function cleanFeed(d) {
    d = d && typeof d === 'object' ? d : {};
    const arr = (a, n) => Array.isArray(a) ? a.slice(0, n) : [];
    return {
      nick: str(d.nick, LIM.nick),
      last: num(d.last) ? d.last : 0,
      bio: str(d.bio, LIM.bio),
      av: assetOk(d.av) ? d.av : '',
      since: num(d.since) && d.since > 0 && d.since < 4e12 ? d.since : 0,
      posts: arr(d.posts, LIM.posts).filter(x => x && pidOk(x.id) && num(x.at) && (str(x.text, LIM.post) || assetOk(x.img)))
        .map(x => ({ id: x.id, at: x.at, text: str(x.text, LIM.post), img: assetOk(x.img) ? x.img : null, mood: MOODS.includes(x.mood) ? x.mood : null, day: num(x.day) && x.day >= 0 && x.day < 1e5 ? Math.floor(x.day) : null })),
      stories: arr(d.stories, LIM.stories).filter(x => x && pidOk(x.id) && num(x.at) && (str(x.text, LIM.story) || assetOk(x.img)))
        .map(x => ({ id: x.id, at: x.at, text: str(x.text, LIM.story), img: assetOk(x.img) ? x.img : null, bg: Number.isInteger(x.bg) && x.bg >= 0 && x.bg < BGS ? x.bg : 0 })),
      follow: uniqBy(arr(d.follow, LIM.follow).filter(x => x && idOk(x.u) && num(x.at)).map(x => ({ u: x.u, at: x.at })), x => x.u),
      replies: arr(d.replies, LIM.replies).filter(x => x && pidOk(x.id) && keyOk(x.to) && num(x.at) && str(x.text, LIM.reply))
        .map(x => ({ id: x.id, to: x.to, at: x.at, text: str(x.text, LIM.reply) })),
      hearts: [...new Set(arr(d.hearts, LIM.hearts).filter(keyOk))],
    };
  }
  // Newest first, capped, so one person's doc never grows without end.
  function trimFeed(d) {
    const by = (a, b) => b.at - a.at;
    return {
      nick: str(d.nick, LIM.nick), last: d.last || 0,
      bio: str(d.bio || '', LIM.bio), av: assetOk(d.av) ? d.av : '', since: num(d.since) ? d.since : 0,
      posts: d.posts.slice().sort(by).slice(0, LIM.posts),
      stories: (d.stories || []).filter(x => (d.last || 0) - x.at < STORY_MS * 2).sort(by).slice(0, LIM.stories),
      follow: (d.follow || []).slice(-LIM.follow),
      replies: d.replies.slice().sort(by).slice(0, LIM.replies),
      hearts: d.hearts.slice(-LIM.hearts),
    };
  }
  function cleanMod(m) {
    m = m && typeof m === 'object' ? m : {};
    const doctors = {};
    if (m.doctors && typeof m.doctors === 'object') {
      for (const [id, v] of Object.entries(m.doctors)) if (idOk(id) && v && str(v.name, 80)) doctors[id] = { name: str(v.name, 80), spec: str(v.spec, 60) };
    }
    return {
      hidden: Array.isArray(m.hidden) ? m.hidden.filter(keyOk).slice(0, 2000) : [],
      banned: Array.isArray(m.banned) ? m.banned.filter(idOk).slice(0, 2000) : [],
      doctors,
    };
  }
  function cleanApply(d) {
    d = d && typeof d === 'object' ? d : {};
    const a = { name: str(d.name, 80), spec: str(d.spec, 60), country: str(d.country, 60), reg: str(d.reg, 40), at: num(d.at) ? d.at : 0 };
    return a.name && a.reg ? a : null;
  }
  const cleanReport = d => (d && Array.isArray(d.keys) ? [...new Set(d.keys.filter(keyOk))].slice(-50) : []);
  // Every person's doc → one list of posts, newest first, each with its replies and support count.
  function buildFeed(docs, mod) {
    const m = cleanMod(mod), hidden = new Set(m.hidden), banned = new Set(m.banned);
    const posts = [], replies = {}, hearts = {};
    for (const [uid, raw] of Object.entries(docs || {})) {
      if (!idOk(uid) || banned.has(uid)) continue;
      const d = cleanFeed(raw);
      for (const p of d.posts) {
        const key = uid + ':' + p.id;
        if (!hidden.has(key)) posts.push({ ...p, key, uid, nick: d.nick, doctor: m.doctors[uid] || null });
      }
      for (const r of d.replies) {
        const key = uid + ':' + r.id;
        if (!hidden.has(key)) (replies[r.to] = replies[r.to] || []).push({ ...r, key, uid, nick: d.nick, doctor: m.doctors[uid] || null });
      }
      for (const h of d.hearts) hearts[h] = (hearts[h] || 0) + 1;
    }
    posts.sort((a, b) => b.at - a.at);
    for (const p of posts) { p.replies = (replies[p.key] || []).sort((a, b) => a.at - b.at); p.hearts = hearts[p.key] || 0; }
    return posts;
  }

  const uniqBy = (a, k) => { const seen = new Set(); return a.filter(x => { const v = k(x); if (seen.has(v)) return false; seen.add(v); return true; }); };

  // Everyone's public profile: name, bio, photo, smoke-free date, who they follow, stories still up.
  function buildPeople(docs, mod, now) {
    const m = cleanMod(mod), banned = new Set(m.banned), out = {}, t = now || Date.now();
    for (const [uid, raw] of Object.entries(docs || {})) {
      if (!idOk(uid) || banned.has(uid)) continue;
      const d = cleanFeed(raw), doctor = m.doctors[uid] || null;
      out[uid] = {
        uid, nick: d.nick, name: doctor ? doctor.name : d.nick, bio: d.bio, av: d.av, since: d.since, doctor, last: d.last,
        follow: d.follow.filter(f => !banned.has(f.u)), posts: d.posts.length,
        stories: d.stories.filter(x => t - x.at < STORY_MS && !m.hidden.includes(uid + ':' + x.id)).sort((a, b) => a.at - b.at).map(x => ({ ...x, key: uid + ':' + x.id })),
      };
    }
    return out;
  }

  /* ---------- private messages: dm/<id> holds one person's public key and the messages they sent, encrypted ---------- */
  function cleanDm(d) {
    d = d && typeof d === 'object' ? d : {};
    const k = d.pub && typeof d.pub === 'object' ? d.pub : null;
    const pub = k && k.kty === 'EC' && k.crv === 'P-256' && b64Ok(k.x, 64) && b64Ok(k.y, 64) ? { kty: 'EC', crv: 'P-256', x: k.x, y: k.y } : null;
    const out = (Array.isArray(d.out) ? d.out.slice(-LIM.out) : [])
      .filter(x => x && pidOk(x.id) && idOk(x.to) && num(x.at) && b64Ok(x.iv, 24) && b64Ok(x.ct, 1400))
      .map(x => ({ id: x.id, to: x.to, at: x.at, iv: x.iv, ct: x.ct }));
    return { pub, out };
  }
  const trimDm = d => ({ pub: d.pub || null, out: (d.out || []).slice().sort((a, b) => a.at - b.at).slice(-LIM.out) });

  let seq = 0;
  const uid = () => Date.now().toString(36) + (seq++).toString(36) + Math.random().toString(36).slice(2, 8);

  const api = {
    MILESTONES, BADGES, EVENT_TYPES, LANGS, TRIGGERS, CURRENCIES, LIFE_MIN_PER_CIG, DAY, HOUR, MIN,
    triggerStats, hourStats, pledgeStreak, lifeMin, lifeLostDays,
    EXERCISES, ROUTINES, routineSec, CHEMS, MYTHS, QUIZ_LEN, QUIZ_SEC, MOODS, LIM, STORY_MS, BGS, assetOk, buildPeople, cleanDm, trimDm, idOk, keyOk, cleanApply, cleanReport, cleanFeed, trimFeed, cleanMod, buildFeed,
    computeStats, milestones, nextMilestone, recovery, calendar, badges, unlocked, goalStatus, dailySeries, mergeState,
    detectLang, guessCurrency, formatMoney, parseNum, validateProfile, cleanProfile, cleanEvent, parseImport, uid, dayKey,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.NafasCore = api;
})(typeof self !== 'undefined' ? self : this);
