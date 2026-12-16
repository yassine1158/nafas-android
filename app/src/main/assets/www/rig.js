/* Nafas exercise figure: a drawn person with joints, posed by time for each move.
   Front view for side-to-side moves, side view (facing right) for forward moves.
   Legs, and arms pressed on a wall, are solved from where the feet and hands go. */
(function (root) {
  'use strict';
  const L = { torso: 60, uarm: 33, farm: 30, thigh: 46, shin: 46, head: 16 };
  const GROUND = 232;
  const COL = {
    skin: '#e9b48e', skin2: '#c98d69', hair: '#2b211c', shirt: '#7fe3c8', shirt2: '#4fb99c',
    shorts: '#3d7fd0', shorts2: '#2a5fa6', shoe: '#f3f6f5', shoe2: '#c9d4d2', sole: '#21403c', ink: '#2a1d18', lip: '#a8574a',
  };
  const rad = d => d * Math.PI / 180;
  // Direction of a limb at angle a (degrees): 0 points down, positive turns clockwise on screen.
  const dir = a => [-Math.sin(rad(a)), Math.cos(rad(a))];
  const add = (p, v, k = 1) => [p[0] + v[0] * k, p[1] + v[1] * k];
  const wave = (t, per, ph = 0) => Math.sin(2 * Math.PI * t / per + ph);
  const ease = (t, per) => (1 - Math.cos(2 * Math.PI * t / per)) / 2;

  // Two-bone solve: the middle joint on the side that `pick` prefers.
  function ik(a, b, l1, l2, pick) {
    const dx = b[0] - a[0], dy = b[1] - a[1];
    const d = Math.max(Math.abs(l1 - l2) + 0.01, Math.min(l1 + l2 - 0.01, Math.hypot(dx, dy)));
    const base = Math.atan2(dy, dx), al = Math.acos((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d));
    const j1 = [a[0] + l1 * Math.cos(base + al), a[1] + l1 * Math.sin(base + al)];
    const j2 = [a[0] + l1 * Math.cos(base - al), a[1] + l1 * Math.sin(base - al)];
    const joint = pick(j1, j2) ? j1 : j2;
    const k = Math.hypot(dx, dy) > l1 + l2 ? (l1 + l2) / Math.hypot(dx, dy) : 1;
    return { joint, end: k < 1 ? [a[0] + dx * k, a[1] + dy * k] : b };
  }

  const STAND_F = { view: 'f', P: [100, 142], t: 0, head: 0, sh: 0, arms: [[10, 8], [10, 8]], feet: [[88, GROUND], [112, GROUND]] };
  const STAND_S = { view: 's', P: [100, 142], t: 0, head: 0, sh: 0, arms: [[6, 12], [-4, 10]], feet: [[98, GROUND], [104, GROUND]] };
  const pose = (base, o) => ({ ...base, ...o });

  // Each move: view, how long one loop takes, a still moment for reduced motion, and the pose at time t.
  const MOVES = {
    jacks: { still: 0.5, at: t => { const u = ease(t, 1); return pose(STAND_F, { P: [100, 142 + 2 * u], arms: [[12 + 158 * u, 8 - 4 * u], [12 + 158 * u, 8 - 4 * u]], feet: [[89 - 22 * u, GROUND], [111 + 22 * u, GROUND]] }); } },
    arms: { still: 0.3, at: t => { const a = 86 + 12 * wave(t, 1.1); return pose(STAND_F, { arms: [[a, 0], [a, 0]], sh: -1 - wave(t, 1.1, 1.6) }); } },
    side: { still: 2, at: t => { const s = wave(t, 8), r = Math.max(0, s), l = Math.max(0, -s); return pose(STAND_F, { t: 17 * s, head: 6 * s, arms: [[14 + 152 * r, 8 + 22 * r], [14 + 152 * l, 8 + 22 * l]], feet: [[84, GROUND], [116, GROUND]] }); } },
    shoulders: { still: 0.4, at: t => pose(STAND_F, { sh: -5 - 5 * wave(t, 1.6), arms: [[9 + 2 * wave(t, 1.6, 1.6), 6], [9 + 2 * wave(t, 1.6, 1.6), 6]] }) },
    opener: { still: 1.6, at: t => { const u = ease(t, 3.2); return pose(STAND_S, { t: -6 * u, head: -12 * u, arms: [[-12 - 46 * u, 6], [-6 - 46 * u, 6]] }); } },
    march: { still: 0.28, at: t => { const s = wave(t, 1.1), n = Math.max(0, s), f = Math.max(0, -s); return pose(STAND_S, { P: [100, 142 - 2 * (n + f)], arms: [[-30 * s, 80], [30 * s, 80]], feet: [[100 + 16 * n, GROUND - 36 * n], [102 + 16 * f, GROUND - 36 * f]] }); } },
    knees: { still: 0.45, at: t => { const s = wave(t, 1.8), n = Math.max(0, s), f = Math.max(0, -s); return pose(STAND_S, { P: [100, 142 - 3 * (n + f)], arms: [[38, 70], [32, 70]], feet: [[102 + 22 * n, GROUND - 60 * n], [102 + 22 * f, GROUND - 60 * f]] }); } },
    squat: { still: 1.2, at: t => { const u = ease(t, 2.4); return pose(STAND_S, { P: [100 - 16 * u, 142 + 40 * u], t: 30 * u, head: -14 * u, arms: [[18 + 72 * u, 4], [14 + 72 * u, 4]], feet: [[104, GROUND], [100, GROUND]] }); } },
    wallpush: { still: 1.1, wall: true, at: t => {
      const th = 22 + 9 * ease(t, 2.2), ft = [50, GROUND];
      const P = [ft[0] + 90 * Math.sin(rad(th)), ft[1] - 90 * Math.cos(rad(th))];
      return pose(STAND_S, { P, t: th, head: -th * 0.6, hands: [[170, 98], [170, 102]], feet: [[54, GROUND], [50, GROUND]] });
    } },
    box: { still: 0, box: true, at: () => pose(STAND_F, {}) },
  };

  const f1 = n => Math.round(n * 10) / 10;
  const pt = p => f1(p[0]) + ' ' + f1(p[1]);
  const seg = (a, b, w, c) => `<line x1="${f1(a[0])}" y1="${f1(a[1])}" x2="${f1(b[0])}" y2="${f1(b[1])}" stroke="${c}" stroke-width="${w}" stroke-linecap="round"/>`;
  const dot = (p, r, c) => `<circle cx="${f1(p[0])}" cy="${f1(p[1])}" r="${r}" fill="${c}"/>`;
  const lerp = (a, b, k) => [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k];

  // Everything about one pose, in drawing order.
  function draw(p) {
    const side = p.view === 's';
    const up = [Math.sin(rad(p.t)), -Math.cos(rad(p.t))], down = [-up[0], -up[1]], right = [Math.cos(rad(p.t)), Math.sin(rad(p.t))];
    const P = p.P, S = add(P, up, L.torso);
    const sh = p.sh || 0;
    const shoulders = side ? [add(add(S, down, 5 - sh), right, -2), add(add(S, down, 5 - sh), right, 1)] : [add(add(S, down, 5 - sh), right, -21), add(add(S, down, 5 - sh), right, 21)];
    const hips = side ? [P, P] : [add(P, right, -10), add(P, right, 10)];
    const out = [];
    // arms: [shoulder, elbow, wrist] for left/near (0) and right/far (1)
    const arms = [0, 1].map(i => {
      const s0 = shoulders[i];
      if (p.hands) { const r = ik(s0, p.hands[i], L.uarm, L.farm, (a, b) => a[1] > b[1]); return [s0, r.joint, r.end]; }
      const [a, e] = p.arms[i];
      const abs = side ? p.t - a : (i === 0 ? p.t + a : p.t - a);
      const el = add(s0, dir(abs), L.uarm);
      const fa = side ? abs - e : (i === 0 ? abs + e : abs - e);
      return [s0, el, add(el, dir(fa), L.farm)];
    });
    const legs = [0, 1].map(i => {
      const h = hips[i], ft = p.feet[i];
      const r = ik(h, ft, L.thigh, L.shin, side ? (a, b) => a[0] > b[0] : i === 0 ? (a, b) => a[0] < b[0] : (a, b) => a[0] > b[0]);
      return [h, r.joint, r.end];
    });
    const limbArm = (a, far) => {
      const sk = far ? COL.skin2 : COL.skin, sh2 = far ? COL.shirt2 : COL.shirt;
      return seg(a[0], a[1], 13, sk) + seg(a[1], a[2], 11, sk) + dot(a[2], 6.2, sk) + seg(a[0], lerp(a[0], a[1], 0.5), 16, sh2);
    };
    const limbLeg = (g, far, i) => {
      const sk = far ? COL.skin2 : COL.skin, sr = far ? COL.shorts2 : COL.shorts, so = far ? COL.shoe2 : COL.shoe;
      const ank = g[2];
      const legs3 = seg(g[0], g[1], 17, sk) + seg(g[1], g[2], 14, sk) + seg(g[0], lerp(g[0], g[1], 0.6), 20, sr);
      if (!side) {
        const x = ank[0] + (i === 0 ? -2 : 2);
        return legs3 + `<ellipse cx="${f1(x)}" cy="${f1(ank[1] + 2)}" rx="9.5" ry="6.5" fill="${so}"/><path d="M${f1(x - 8.5)} ${f1(ank[1] + 5.5)}H${f1(x + 8.5)}" stroke="${COL.sole}" stroke-width="2.4" stroke-linecap="round"/>`;
      }
      let v = [g[2][0] - g[1][0], g[2][1] - g[1][1]];
      if (ank[1] >= GROUND - 1) v = [0, 1];
      const n = Math.hypot(v[0], v[1]) || 1, fw = [v[1] / n, -v[0] / n], dn = [v[0] / n, v[1] / n];
      const heel = add(ank, fw, -3), toe = add(ank, fw, 13);
      return legs3 + seg(heel, toe, 11, so) + seg(add(heel, dn, 4.5), add(toe, dn, 4.5), 3, COL.sole);
    };
    // shadow on the floor
    out.push(`<ellipse cx="${f1((p.feet[0][0] + p.feet[1][0]) / 2)}" cy="${GROUND + 9}" rx="46" ry="6" fill="rgba(0,0,0,.28)"/>`);
    if (side) { out.push(limbArm(arms[1], true)); out.push(limbLeg(legs[1], true, 1)); }
    else { out.push(limbLeg(legs[0], false, 0)); out.push(limbLeg(legs[1], false, 1)); }
    // shorts across the hips
    out.push(side ? dot(P, 14, COL.shorts) : seg(add(hips[0], up, 3), add(hips[1], up, 3), 26, COL.shorts));
    if (side) out.push(limbLeg(legs[0], false, 0));
    // torso: a shirt shaped wider at the chest
    const w1 = side ? [-11, 13] : [-24, 24], w2 = side ? [-11, 10] : [-18, 18];
    const a1 = add(add(S, right, w1[0]), down, 3), a2 = add(add(S, right, w1[1]), down, side ? 8 : 3);
    const b2 = add(add(P, right, w2[1]), up, 6), b1 = add(add(P, right, w2[0]), up, 6);
    out.push(`<path d="M${pt(a1)}Q${pt(add(S, up, 3))} ${pt(a2)}L${pt(b2)}Q${pt(add(P, down, 1))} ${pt(b1)}Z" fill="${COL.shirt}" stroke="${COL.shirt}" stroke-width="7" stroke-linejoin="round"/>`);
    if (!side) out.push(`<path d="M${pt(add(add(S, right, -8), down, 2))}Q${pt(add(S, down, 9))} ${pt(add(add(S, right, 8), down, 2))}" fill="none" stroke="${COL.shirt2}" stroke-width="2.5" stroke-linecap="round"/>`);
    out.push(side ? limbArm(arms[0], false) : limbArm(arms[0], false) + limbArm(arms[1], false));
    // neck and head
    const hu = [Math.sin(rad(p.t + (p.head || 0))), -Math.cos(rad(p.t + (p.head || 0)))], hr = [-hu[1], hu[0]];
    const neckTop = add(S, hu, 9), H = add(S, hu, 24);
    out.push(seg(add(S, down, 2), neckTop, 11, COL.skin2));
    if (side) {
      out.push(dot(add(add(H, hr, -3), hu, 2.5), 17.5, COL.hair));
      out.push(dot(add(add(H, hr, 2), hu, -1), 15.5, COL.skin));
      out.push(dot(add(add(H, hr, 15.5), hu, -2), 3.2, COL.skin));
      out.push(`<path d="M${pt(add(add(H, hr, -12), hu, 14))}Q${pt(add(add(H, hr, 6), hu, 21))} ${pt(add(add(H, hr, 16), hu, 8))}L${pt(add(add(H, hr, -2), hu, 6))}Z" fill="${COL.hair}"/>`);
      out.push(dot(add(add(H, hr, -2), hu, -1), 3.4, COL.skin2));
      out.push(dot(add(add(H, hr, 8.5), hu, 2), 1.8, COL.ink));
      out.push(seg(add(add(H, hr, 6), hu, 6), add(add(H, hr, 11), hu, 6.5), 1.8, COL.hair));
      out.push(seg(add(add(H, hr, 9.5), hu, -7), add(add(H, hr, 13), hu, -6.5), 1.6, COL.lip));
    } else {
      out.push(dot(add(H, hr, -15.5), 3.6, COL.skin2) + dot(add(H, hr, 15.5), 3.6, COL.skin2));
      out.push(dot(add(H, hu, 2.5), 17.5, COL.hair));
      out.push(dot(add(H, hu, -1.5), 15.5, COL.skin));
      for (const k of [-1, 1]) {
        out.push(dot(add(add(H, hr, 5.5 * k), hu, 1), 1.9, COL.ink));
        out.push(seg(add(add(H, hr, 3 * k), hu, 5), add(add(H, hr, 8 * k), hu, 5.3), 1.7, COL.hair));
      }
      out.push(`<path d="M${pt(add(add(H, hr, -4), hu, -6))}Q${pt(add(H, hu, -9))} ${pt(add(add(H, hr, 4), hu, -6))}" fill="none" stroke="${COL.lip}" stroke-width="1.6" stroke-linecap="round"/>`);
      out.push(`<path d="M${pt(add(add(H, hr, -15), hu, 4))}Q${pt(add(add(H, hr, -4), hu, 15))} ${pt(add(add(H, hr, 9), hu, 8))}Q${pt(add(add(H, hr, 14), hu, 12))} ${pt(add(add(H, hr, 15), hu, 4))}Q${pt(add(H, hu, 22))} ${pt(add(add(H, hr, -15), hu, 4))}Z" fill="${COL.hair}"/>`);
    }
    return out.join('');
  }

  const WALL = `<rect x="176" y="18" width="12" height="${GROUND - 9}" rx="3" fill="rgba(255,255,255,.16)"/><path d="M176 ${GROUND + 9}H196" stroke="rgba(255,255,255,.16)" stroke-width="3"/>`;
  // Box breathing: a square traced one side every 4 s, with a dot on the current spot.
  function square(t) {
    const x = 36, y = 61, s = 128, per = 4 * s, d = ((t == null ? 16 : t) % 16) / 16 * per;
    const k = Math.min(1, (d % s) / s), side = Math.min(3, Math.floor(d / s));
    const c = [[x, y + s], [x, y], [x + s, y], [x + s, y + s]];
    const a = c[side], b = c[(side + 1) % 4], dotAt = [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k];
    const path = `M${x} ${y + s}V${y}H${x + s}V${y + s}Z`;
    return `<path d="${path}" fill="rgba(127,227,200,.07)" stroke="rgba(255,255,255,.14)" stroke-width="8" stroke-linejoin="round"/>` +
      `<path d="${path}" fill="none" stroke="#7fe3c8" stroke-width="8" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="${f1(t == null ? per : d)} ${per}"/>` +
      dot(dotAt, 11, '#fff') + dot(dotAt, 18, 'rgba(255,255,255,.16)');
  }
  function svg(id, t) {
    const m = MOVES[id] || MOVES.box;
    if (m.box) return square(t);
    return (m.wall ? WALL : '') + draw(m.at(t == null ? m.still : t));
  }
  const api = { MOVES, svg, draw, ik, GROUND, VIEWBOX: '0 0 200 250' };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.NafasRig = api;
})(typeof self !== 'undefined' ? self : this);
