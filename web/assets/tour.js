/* Roomy website: the working app preview in the phone.
   Layout, colours, words and springs follow the SwiftUI views in ios/ (HomeView, GroupReviewView,
   PileReviewView, DeckView, DoneView). Everything runs on a made-up sample library. */
(() => {
  'use strict';

  /* ======================================================================
     Sample photos, drawn as small SVG scenes so the page makes no requests
     ====================================================================== */
  let uid = 0;
  const rand = seed => {
    let s = (Math.imul(seed + 1, 2654435761) >>> 0) || 1;
    return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s / 4294967296 };
  };
  const lg = (id, stops, x2 = 0, y2 = 1) => `<linearGradient id="${id}" x1="0" y1="0" x2="${x2}" y2="${y2}">${stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>`;
  const pick = (r, a) => a[Math.floor(r() * a.length)];

  const SCENES = {
    sunset(r, id) {
      const h = 8 + r() * 26, sx = 25 + r() * 50;
      return `<defs>${lg(id, [[0, `hsl(${255 + r() * 25} 42% 28%)`], [.5, `hsl(${(h + 335) % 360} 68% 58%)`], [.66, `hsl(${h + 12} 92% 66%)`]])}</defs>
        <rect width="100" height="100" fill="url(#${id})"/><circle cx="${sx}" cy="62" r="${8 + r() * 5}" fill="hsl(45 100% 82%)"/>
        <rect y="64" width="100" height="36" fill="hsl(228 38% 24%)"/>
        <g fill="hsl(40 100% 78%)" opacity=".55"><rect x="${sx - 9}" y="67" width="18" height="1.2" rx=".6"/><rect x="${sx - 6}" y="71" width="12" height="1" rx=".5"/><rect x="${sx - 3}" y="75" width="6" height=".9" rx=".45"/></g>
        <path d="M0 ${70 + r() * 6} Q22 ${58 + r() * 6} 42 ${68 + r() * 4} T84 ${64 + r() * 5} T100 70 V100 H0Z" fill="hsl(232 34% 13%)"/>`;
    },
    mountains(r, id) {
      const h = 195 + r() * 20;
      return `<defs>${lg(id, [[0, `hsl(${h} 70% 62%)`], [1, `hsl(${h - 10} 60% 88%)`]])}</defs>
        <rect width="100" height="100" fill="url(#${id})"/>
        <path d="M-5 70 L${18 + r() * 10} ${34 + r() * 8} L45 62 L${62 + r() * 8} ${28 + r() * 8} L105 66 V100 H-5Z" fill="hsl(${h + 10} 18% 62%)"/>
        <path d="M${57 + r() * 4} 36 L${66} 28 L${74} 38 L69 36 L64 40Z" fill="#fff" opacity=".9"/>
        <path d="M-5 80 L22 54 L40 72 L58 50 L80 70 L105 58 V100 H-5Z" fill="hsl(${h + 20} 22% 38%)"/>
        <rect y="82" width="100" height="18" fill="hsl(${h} 45% 48%)"/><rect y="82" width="100" height="1.2" fill="#fff" opacity=".35"/>`;
    },
    city(r, id) {
      let b = '', x = -4;
      while (x < 104) {
        const w = 9 + r() * 11, ht = 30 + r() * 42, top = 100 - ht;
        b += `<rect x="${x}" y="${top}" width="${w}" height="${ht}" fill="hsl(${235 + r() * 15} 30% ${12 + r() * 8}%)"/>`;
        for (let k = 0; k < 5; k++) b += `<rect x="${x + 2 + r() * (w - 4)}" y="${top + 4 + r() * (ht - 8)}" width="1.6" height="2" fill="hsl(${40 + r() * 15} 100% ${70 + r() * 15}%)"/>`;
        x += w + 1;
      }
      return `<defs>${lg(id, [[0, 'hsl(242 45% 14%)'], [.7, `hsl(${280 + r() * 30} 40% 30%)`], [1, 'hsl(20 60% 45%)']])}</defs>
        <rect width="100" height="100" fill="url(#${id})"/><circle cx="${15 + r() * 70}" cy="${12 + r() * 14}" r="3" fill="#F5F1E3" opacity=".9"/>${b}`;
    },
    beach(r, id) {
      const ux = 20 + r() * 50;
      return `<defs>${lg(id, [[0, 'hsl(198 80% 62%)'], [1, 'hsl(190 70% 86%)']])}</defs>
        <rect width="100" height="100" fill="url(#${id})"/>
        <rect y="${48 + r() * 6}" width="100" height="22" fill="hsl(${178 + r() * 10} 60% 46%)"/>
        <path d="M0 66 Q25 60 50 66 T100 64 V100 H0Z" fill="hsl(40 60% 82%)"/>
        <path d="M0 65 Q25 59 50 65 T100 63" stroke="#fff" stroke-width="1.4" fill="none" opacity=".8"/>
        <path d="M${ux} 64 L${ux + 1} 84" stroke="hsl(30 30% 35%)" stroke-width="1"/>
        <path d="M${ux - 12} 66 Q${ux} 52 ${ux + 13} 66Z" fill="${pick(r, ['hsl(355 75% 60%)', 'hsl(45 90% 58%)', 'hsl(200 70% 45%)'])}"/>`;
    },
    forest(r, id) {
      let t = '';
      for (let layer = 0; layer < 3; layer++) {
        const l = 52 - layer * 12, y = 58 + layer * 12;
        for (let x = -6; x < 106; x += 8 + r() * 6) {
          const hgt = 22 + r() * 18;
          t += `<path d="M${x} ${y + 30} L${x + 6} ${y - hgt + 30} L${x + 12} ${y + 30}Z" fill="hsl(${140 + r() * 20} 30% ${l - 18}%)"/>`;
        }
      }
      return `<defs>${lg(id, [[0, 'hsl(160 25% 78%)'], [1, 'hsl(150 25% 55%)']])}</defs><rect width="100" height="100" fill="url(#${id})"/>${t}`;
    },
    dunes(r, id) {
      return `<defs>${lg(id, [[0, 'hsl(28 70% 70%)'], [1, 'hsl(40 80% 86%)']])}</defs>
        <rect width="100" height="100" fill="url(#${id})"/><circle cx="${20 + r() * 60}" cy="28" r="7" fill="hsl(45 100% 92%)"/>
        <path d="M0 64 Q30 ${44 + r() * 8} 60 60 T100 56 V100 H0Z" fill="hsl(26 62% 56%)"/>
        <path d="M0 78 Q40 ${58 + r() * 8} 70 74 T100 72 V100 H0Z" fill="hsl(22 58% 44%)"/>`;
    },
    snow(r, id) {
      let t = '';
      for (let k = 0; k < 6; k++) { const x = r() * 100, y = 66 + r() * 12; t += `<path d="M${x} ${y} l4 -14 l4 14Z" fill="hsl(160 30% 22%)"/>` }
      return `<defs>${lg(id, [[0, 'hsl(210 50% 80%)'], [1, 'hsl(210 40% 94%)']])}</defs>
        <rect width="100" height="100" fill="url(#${id})"/><path d="M0 62 Q35 48 70 60 T100 58 V100 H0Z" fill="#F8FAFC"/>${t}<path d="M0 80 Q50 70 100 80 V100 H0Z" fill="#fff"/>`;
    },
    flowers(r, id) {
      let f = '';
      for (let k = 0; k < 7; k++) {
        const x = 8 + r() * 84, y = 30 + r() * 62, s = 4 + r() * 5, c = pick(r, ['hsl(340 75% 70%)', 'hsl(48 95% 62%)', 'hsl(280 50% 72%)', 'hsl(10 85% 66%)', '#fff']);
        for (let p = 0; p < 6; p++) { const a = p * Math.PI / 3; f += `<circle cx="${(x + Math.cos(a) * s).toFixed(1)}" cy="${(y + Math.sin(a) * s).toFixed(1)}" r="${(s * .62).toFixed(1)}" fill="${c}"/>` }
        f += `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${(s * .45).toFixed(1)}" fill="hsl(40 90% 45%)"/>`;
      }
      return `<defs>${lg(id, [[0, 'hsl(120 30% 55%)'], [1, 'hsl(110 35% 32%)']])}</defs><rect width="100" height="100" fill="url(#${id})"/>${f}`;
    },
    food(r) {
      let bits = '';
      for (let k = 0; k < 6; k++) bits += `<circle cx="${40 + r() * 20}" cy="${40 + r() * 20}" r="${4 + r() * 6}" fill="${pick(r, ['hsl(5 70% 52%)', 'hsl(95 45% 45%)', 'hsl(42 85% 58%)', 'hsl(25 60% 40%)'])}"/>`;
      return `<rect width="100" height="100" fill="hsl(${20 + r() * 15} 35% ${38 + r() * 10}%)"/>
        <g opacity=".18" stroke="#000" stroke-width=".8"><path d="M0 22H100M0 47H100M0 72H100"/></g>
        <circle cx="50" cy="50" r="34" fill="#F4F1EC"/><circle cx="50" cy="50" r="27" fill="#FFFFFF"/>${bits}
        <rect x="88" y="18" width="3" height="64" rx="1.5" fill="#C9CDD2"/>`;
    },
    coffee(r) {
      return `<rect width="100" height="100" fill="hsl(${28 + r() * 10} 32% ${62 + r() * 10}%)"/>
        <circle cx="50" cy="52" r="33" fill="#F7F5F2"/><circle cx="50" cy="52" r="23" fill="#fff"/><circle cx="50" cy="52" r="19" fill="hsl(25 55% 30%)"/>
        <path d="M50 60 C38 52 40 42 47 44 C49 45 50 47 50 48 C50 47 51 45 53 44 C60 42 62 52 50 60Z" fill="hsl(35 60% 85%)"/>
        <rect x="76" y="48" width="14" height="7" rx="3.5" fill="#F7F5F2"/>`;
    },
    cake(r) {
      const c = pick(r, ['hsl(340 70% 80%)', 'hsl(200 60% 80%)', 'hsl(45 80% 78%)']);
      return `<rect width="100" height="100" fill="hsl(${300 + r() * 40} 40% 92%)"/><rect y="74" width="100" height="26" fill="hsl(30 30% 80%)"/>
        <rect x="24" y="48" width="52" height="28" rx="4" fill="${c}"/><rect x="24" y="48" width="52" height="7" rx="3" fill="#fff"/>
        <g fill="#fff">${[34, 44, 56, 66].map(x => `<rect x="${x - 1.2}" y="36" width="2.4" height="12" rx="1"/>`).join('')}</g>
        <g fill="hsl(40 100% 60%)">${[34, 44, 56, 66].map(x => `<ellipse cx="${x}" cy="33" rx="1.8" ry="3"/>`).join('')}</g>`;
    },
    portrait(r, id) {
      const skin = pick(r, ['#F1C9A5', '#E0AC86', '#C68863', '#8D5A3B', '#5C3A24']);
      const hair = pick(r, ['#2A1D16', '#4A3123', '#8A5A35', '#C59B5F', '#1C1C1E']);
      const shirt = pick(r, ['hsl(210 50% 45%)', 'hsl(160 45% 38%)', 'hsl(355 55% 52%)', 'hsl(40 70% 55%)', 'hsl(260 30% 45%)']);
      const bg = r() * 360;
      return `<defs>${lg(id, [[0, `hsl(${bg} 35% 80%)`], [1, `hsl(${bg + 30} 30% 62%)`]], 1, 1)}</defs>
        <rect width="100" height="100" fill="url(#${id})"/>
        <path d="M14 100 C16 78 30 70 50 70 C70 70 84 78 86 100Z" fill="${shirt}"/>
        <rect x="43" y="56" width="14" height="16" rx="6" fill="${skin}"/>
        <ellipse cx="50" cy="44" rx="16" ry="19" fill="${skin}"/>
        <path d="M33 44 C31 24 44 20 52 21 C64 22 70 30 67 46 C66 36 60 31 50 31 C41 31 36 36 33 44Z" fill="${hair}"/>`;
    },
  };
  const KINDS = Object.keys(SCENES);
  const scene = (kind, seed = 1, v = 0) => {
    const r = rand(seed * 31 + KINDS.indexOf(kind) * 7);
    const id = `rp${++uid}`;
    const body = (SCENES[kind] || SCENES.sunset)(r, id);
    const t = v ? ` transform="translate(50 50) scale(${(1.06 + v * .025).toFixed(3)}) rotate(${(v * 1.1).toFixed(1)}) translate(${(-50 + v * 1.4).toFixed(1)} ${(-50 - v * .8).toFixed(1)})"` : '';
    return `<svg viewBox="0 0 100 100" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><g${t}>${body}</g></svg>`;
  };
  window.roomyScene = scene;

  /* Screenshots, drawn as light app screens */
  const T = (x, y, s, w, txt, fill = '#111', anchor = 'start') => `<text x="${x}" y="${y}" font-size="${s}" font-weight="${w}" fill="${fill}" text-anchor="${anchor}" font-family="system-ui,-apple-system,sans-serif">${txt}</text>`;
  const lines = (x, y, n, w = 60, gap = 6, c = '#D5D8DD') => Array.from({ length: n }, (_, i) => `<rect x="${x}" y="${y + i * gap}" width="${w - (i % 3) * 9}" height="2.6" rx="1.3" fill="${c}"/>`).join('');
  const SHOTS = {
    code: r => `<rect width="100" height="100" fill="#F2F2F7"/><rect width="100" height="18" fill="#F9F9FB"/>${T(50, 12, 6, 600, 'Messages', '#111', 'middle')}
      <rect x="8" y="28" width="70" height="30" rx="9" fill="#E5E5EA"/>${T(13, 38, 5.6, 400, 'Your verification code is')}${T(13, 50, 9, 700, String(100000 + Math.floor(r() * 899999)))}${lines(8, 66, 2, 50)}`,
    boarding: r => `<rect width="100" height="100" fill="#EEF1F5"/><rect x="8" y="8" width="84" height="92" rx="7" fill="#fff"/><rect x="8" y="8" width="84" height="20" rx="7" fill="hsl(${205 + r() * 30} 70% 42%)"/>
      ${T(14, 21, 6, 700, 'BOARDING PASS', '#fff')}${T(14, 40, 11, 700, pick(r, ['BLR', 'DEL', 'BOM', 'SFO', 'JFK']))}${T(86, 40, 11, 700, pick(r, ['GOI', 'HYD', 'LHR', 'SEA', 'DXB']), '#111', 'end')}${T(50, 39, 7, 400, '→', '#8E8E93', 'middle')}
      <g fill="#111">${Array.from({ length: 49 }, (_, i) => (r() > .5 ? `<rect x="${32 + (i % 7) * 5}" y="${52 + Math.floor(i / 7) * 5}" width="5" height="5"/>` : '')).join('')}</g>`,
    ticket: r => `<defs>${lg('tk' + (++uid), [[0, 'hsl(275 55% 35%)'], [1, 'hsl(320 60% 45%)']])}</defs><rect width="100" height="100" fill="url(#tk${uid})"/>
      <rect x="12" y="14" width="76" height="76" rx="8" fill="#fff"/>${T(20, 30, 7, 700, pick(r, ['Live in concert', 'Cinema', 'Match day', 'Theatre']))}${T(20, 41, 5.5, 400, `Row ${pick(r, ['C', 'F', 'K', 'M'])} · Seat ${4 + Math.floor(r() * 20)}`, '#6B7079')}
      <g fill="#111">${Array.from({ length: 26 }, (_, i) => `<rect x="${20 + i * 2.3}" y="56" width="${r() > .5 ? 1.4 : .7}" height="22"/>`).join('')}</g>`,
    delivery: r => `<rect width="100" height="100" fill="#fff"/>${T(10, 22, 8, 700, 'Arriving today')}${T(10, 32, 5.5, 400, `Order #${Math.floor(r() * 90000 + 10000)}`, '#6B7079')}
      <rect x="10" y="46" width="80" height="3" rx="1.5" fill="#E5E5EA"/><rect x="10" y="46" width="${50 + r() * 25}" height="3" rx="1.5" fill="#34C759"/>
      ${[10, 37, 63, 90].map((x, i) => `<circle cx="${x}" cy="47.5" r="3" fill="${i < 3 ? '#34C759' : '#E5E5EA'}"/>`).join('')}
      <rect x="10" y="60" width="22" height="22" rx="5" fill="hsl(30 50% 70%)"/>${lines(38, 64, 3, 50)}`,
    payment: r => `<rect width="100" height="100" fill="#fff"/><circle cx="50" cy="34" r="13" fill="#34C759"/><path d="M44 34 l4 4 l8 -8" stroke="#fff" stroke-width="3" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
      ${T(50, 60, 7, 700, 'Payment successful', '#111', 'middle')}${T(50, 74, 10, 700, String(Math.floor(200 + r() * 4800)) + '.00', '#111', 'middle')}${lines(25, 84, 1, 50)}`,
    receipt: r => `<rect width="100" height="100" fill="#E9EAEE"/><path d="M18 6 H82 V96 L76 92 L70 96 L64 92 L58 96 L52 92 L46 96 L40 92 L34 96 L28 92 L22 96 L18 92Z" fill="#fff"/>
      ${T(50, 18, 6, 700, pick(r, ['CAFÉ', 'MARKET', 'PHARMACY', 'BOOKSHOP']), '#111', 'middle')}${lines(24, 28, 6, 52, 6)}<rect x="24" y="68" width="52" height=".6" fill="#111"/>${T(24, 78, 6, 700, 'TOTAL')}${T(76, 78, 6, 700, (r() * 90 + 10).toFixed(2), '#111', 'end')}`,
    chat: r => `<rect width="100" height="100" fill="#fff"/><rect width="100" height="16" fill="#F7F7F8"/>${T(50, 11, 5.6, 600, pick(r, ['Mom', 'Team', 'Ana', 'Rahul']), '#111', 'middle')}
      <rect x="8" y="22" width="${40 + r() * 20}" height="11" rx="5.5" fill="#E9E9EB"/><rect x="${42 - r() * 10}" y="38" width="${50}" height="11" rx="5.5" fill="#0A84FF"/><rect x="8" y="54" width="${30 + r() * 30}" height="11" rx="5.5" fill="#E9E9EB"/><rect x="${50 - r() * 10}" y="70" width="42" height="18" rx="7" fill="#0A84FF"/>`,
    map: r => `<rect width="100" height="100" fill="#EFEAE0"/><path d="M0 ${30 + r() * 20} L100 ${40 + r() * 30}" stroke="#fff" stroke-width="6"/><path d="M${30 + r() * 20} 0 L${50 + r() * 20} 100" stroke="#fff" stroke-width="5"/>
      <path d="M0 80 Q40 70 100 90" stroke="#F7D774" stroke-width="4" fill="none"/><rect x="62" y="10" width="26" height="20" rx="3" fill="#CFE5C8"/><circle cx="48" cy="48" r="6" fill="#FF3B30"/><circle cx="48" cy="48" r="2.4" fill="#fff"/>`,
    article: () => `<rect width="100" height="100" fill="#fff"/><rect x="8" y="10" width="70" height="6" rx="2" fill="#1C1C1E"/><rect x="8" y="20" width="56" height="6" rx="2" fill="#1C1C1E"/>${lines(8, 34, 9, 84, 6.5)}`,
    settings: () => `<rect width="100" height="100" fill="#F2F2F7"/>${T(8, 16, 8, 700, 'Settings')}<rect x="6" y="24" width="88" height="70" rx="7" fill="#fff"/>
      ${[0, 1, 2, 3, 4].map(i => `<rect x="12" y="${30 + i * 13}" width="8" height="8" rx="2" fill="${['#FF9500', '#0A84FF', '#34C759', '#FF2D55', '#8E8E93'][i]}"/><rect x="25" y="${32.5 + i * 13}" width="${34 + (i * 7) % 20}" height="3" rx="1.5" fill="#C7C7CC"/>`).join('')}`,
  };
  const shot = (kind, seed = 1) => `<svg viewBox="0 0 100 100" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${(SHOTS[kind] || SHOTS.article)(rand(seed * 13 + 5))}</svg>`;

  /* ======================================================================
     Set-up
     ====================================================================== */
  const ios = document.getElementById('ios');
  if (!ios) return;
  const $ = (s, el = ios) => el.querySelector(s);
  const $$ = (s, el = ios) => [...el.querySelectorAll(s)];
  const device = ios.closest('.device'), wrap = ios.closest('.device-wrap');
  const viewsEl = $('#views'), home = $('[data-view="home"]', viewsEl), homeScroll = $('.scroll', home);
  const reduce = matchMedia('(prefers-reduced-motion: reduce)');
  const still = () => reduce.matches;
  const rootStyle = getComputedStyle(document.documentElement);
  const ease = n => rootStyle.getPropertyValue(`--${n}`).trim() || 'ease';
  const W = 393, H = 852;
  const wait = ms => new Promise(res => setTimeout(res, still() ? 0 : ms));
  const icon = (id, cls = '') => `<svg${cls ? ` class="${cls}"` : ''} aria-hidden="true"><use href="#i-${id}"/></svg>`;
  const el = html => { const t = document.createElement('template'); t.innerHTML = html.trim(); return t.content.firstElementChild };
  const haptic = (ms = 8) => { try { navigator.vibrate?.(ms) } catch { /* not supported */ } };
  const toast = msg => window.roomyToast?.(msg);
  const GB = 1e9, MB = 1e6;
  const fmt = b => {
    if (b < 1e3) return '0 KB';
    const [u, d] = b >= GB ? ['GB', GB] : b >= MB ? ['MB', MB] : ['KB', 1e3];
    const v = b / d, t = Math.round(v * 10) / 10;
    return `${t < 10 ? t.toFixed(1) : Math.round(v)} ${u}`;
  };
  const num = n => Math.round(n).toLocaleString('en-US');
  const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
  const dateLabel = d => d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });
  const timeLabel = d => d.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' });

  // Scale the 393 x 852 point screen to the size of the phone on the page.
  const fit = () => {
    const w = wrap.clientWidth;
    if (w) device.style.setProperty('--s', (w / 417).toFixed(4));
  };
  new ResizeObserver(fit).observe(wrap);
  fit();
  const scale = () => ios.getBoundingClientRect().width / W || 1;

  for (const p of $$('.ph[data-scene]')) { const [k, s] = p.dataset.scene.split(':'); p.innerHTML = scene(k, +s) }

  // Number tween with an ease-out curve.
  const tween = (from, to, ms, fn) => new Promise(res => {
    if (still() || ms <= 0) { fn(to); res(); return }
    const t0 = performance.now();
    const step = now => {
      const p = Math.min(1, (now - t0) / ms), e = 1 - Math.pow(1 - p, 3);
      fn(from + (to - from) * e);
      p < 1 ? requestAnimationFrame(step) : res();
    };
    requestAnimationFrame(step);
  });

  /* ======================================================================
     Data: a sample library on a 128 GB iPhone
     ====================================================================== */
  const TOTAL = 128 * GB, USED = 106 * GB, SCANNED = 18240;
  // The sample owner has already freed this much with Roomy; clears in the tour add to it.
  const FREED_BEFORE = 3.1 * GB;
  const RANGES = [['month', 'Last month', .08], ['3m', 'Last 3 months', .22], ['year', 'Last year', .55], ['all', 'All time', 1]];
  const LEGEND = [['code', 'Codes', 18], ['boarding', 'Boarding passes', 6], ['ticket', 'Tickets', 9], ['delivery', 'Deliveries', 11], ['payment', 'Payments', 8], ['receipt', 'Receipts', 7], ['other', 'Other', 2]];
  const DEFS = [
    { id: 'lookalikes', title: 'Look-alikes', icon: 'similar', count: 214, unit: ['extra', 'extras'], bytes: 1.6 * GB, noun: 'photos' },
    { id: 'blurry', title: 'Blurry and dark', icon: 'aperture', count: 96, unit: ['photo', 'photos'], bytes: 412 * MB, smart: true, noun: 'photos', show: 15,
      explain: 'Shots that are out of focus, shaky or almost black. Tap to unmark any you want to keep. Hold to look closer.' },
    { id: 'screens', title: 'Screenshots', icon: 'phone', count: 486, unit: ['screenshot', 'screenshots'], bytes: 702 * MB, noun: 'photos', show: 18,
      explain: 'Every screenshot, oldest first. Tap the ones you no longer need.' },
    { id: 'expired', title: 'Old screenshots', icon: 'clockx', count: 61, unit: ['screenshot', 'screenshots'], bytes: 94 * MB, smart: true, noun: 'photos', show: 15, legend: true,
      explain: 'Codes, passes, tickets and receipts that are past their use. Tap to unmark any you want to keep.' },
    { id: 'videos', title: 'Big videos', icon: 'video', count: 23, unit: ['video', 'videos'], bytes: 6.0 * GB, shrink: 'Compress', noun: 'videos', show: 9,
      explain: 'Your biggest videos. Compress keeps the video and saves about half the space. Hold to play.' },
    { id: 'live', title: 'Live Photos', icon: 'live', count: 312, unit: ['photo', 'photos'], bytes: 974 * MB, shrink: 'Make stills', noun: 'photos', show: 18,
      explain: 'Keep as stills drops the moving part and keeps the photo, with your edits.' },
  ];
  const MEMORIES = [['beach', 7, 1], ['cake', 2, 3], ['mountains', 4, 4], ['portrait', 9, 5], ['city', 5, 7], ['food', 6, 9]];

  const largest = (total, weights) => {
    const sum = weights.reduce((a, b) => a + b, 0) || 1;
    const raw = weights.map(w => total * w / sum), out = raw.map(Math.floor);
    let left = total - out.reduce((a, b) => a + b, 0);
    raw.map((v, i) => [v - Math.floor(v), i]).sort((a, b) => b[0] - a[0]).forEach(([, i]) => { if (left > 0) { out[i]++; left-- } });
    return out;
  };

  let S; // the whole demo state
  const makePile = (def, f) => {
    const r = rand(def.id.length * 97 + Math.round(f * 100));
    const count = Math.max(def.id === 'lookalikes' ? 3 : 2, Math.round(def.count * f));
    const bytes = def.bytes * f;
    const avg = bytes / count;
    const p = { def, items: [], groups: [], hidden: 0, hiddenBytes: 0, hiddenSel: false, hiddenLegend: {} };
    if (def.id === 'lookalikes') {
      const base = new Date(2026, 2, 14, 18, 42);
      const G = [['sunset', 3, 4, 1, 'photo'], ['portrait', 21, 6, 2, 'burst'], ['mountains', 8, 3, 0, 'photo'], ['food', 4, 2, 1, 'photo'], ['beach', 12, 2, 0, 'video'], ['coffee', 5, 3, 2, 'photo']];
      let extras = 0;
      G.forEach(([k, seed, n, best, type], gi) => {
        if (extras + n - 1 > count) return;
        extras += n - 1;
        const d = new Date(base.getTime() - gi * 86400e3 * (9 + gi * 13) - gi * 3600e3 * 3);
        const g = { id: `g${gi}`, k, seed, type, best, date: d, items: [] };
        for (let i = 0; i < n; i++) {
          const b = type === 'video' ? avg * (1.6 + r()) : avg * (.7 + r() * .6);
          g.items.push({ id: `${g.id}-${i}`, k, seed, v: i - best, bytes: b, sel: i !== best, dur: type === 'video' ? 6 + Math.floor(r() * 20) : 0 });
        }
        p.groups.push(g);
      });
      const shownBytes = p.groups.reduce((a, g) => a + g.items.reduce((b, it) => b + (it.sel ? it.bytes : 0), 0), 0);
      p.hidden = count - extras;
      p.hiddenBytes = Math.max(0, bytes - shownBytes);
      p.hiddenSel = true;
      return p;
    }
    const n = Math.min(def.show, count);
    const weights = def.id === 'videos' ? [3.1, 2.5, 2.0, 1.8, 1.6, 1.4, 1.3, 1.15, 1.1] : null;
    const legendCounts = def.legend ? largest(count, LEGEND.map(l => l[2])) : null;
    const legendLeft = legendCounts ? [...legendCounts] : null;
    for (let i = 0; i < n; i++) {
      const it = { id: `${def.id}-${i}`, sel: !!def.smart, bytes: weights ? avg * weights[i] : avg * (.65 + r() * .7) };
      if (def.id === 'blurry') { it.k = pick(r, ['city', 'portrait', 'forest', 'food', 'beach', 'flowers']); it.seed = 40 + i; it.fx = i % 3 === 1 ? 'dark' : i % 3 === 2 ? 'dark blur' : 'blur' }
      else if (def.id === 'screens') { it.shot = ['chat', 'article', 'map', 'settings', 'code', 'receipt', 'delivery', 'chat', 'boarding'][i % 9]; it.seed = 60 + i }
      else if (def.id === 'expired') {
        let li = legendLeft.findIndex(c => c > 0);
        const order = [0, 1, 2, 3, 4, 5, 0, 3, 2, 0, 4, 1, 5, 3, 0];
        if (legendLeft[order[i % order.length]] > 0) li = order[i % order.length];
        legendLeft[li]--;
        it.kind = LEGEND[li][0]; it.shot = it.kind === 'other' ? 'article' : it.kind; it.seed = 80 + i;
      }
      else if (def.id === 'videos') { it.k = ['beach', 'city', 'mountains', 'portrait', 'sunset', 'forest', 'cake', 'dunes', 'snow'][i]; it.seed = 90 + i; it.dur = Math.max(20, Math.round(it.bytes / (110 * MB) * 60)) }
      else { it.k = KINDS[(i * 5) % KINDS.length]; it.seed = 120 + i; it.live = true }
      p.items.push(it);
    }
    if (legendLeft) LEGEND.forEach(([k], i) => { p.hiddenLegend[k] = legendLeft[i] });
    const shown = p.items.reduce((a, it) => a + it.bytes, 0);
    p.hidden = count - n;
    p.hiddenBytes = p.hidden ? Math.max(0, bytes - shown) : 0;
    p.hiddenSel = !!def.smart;
    return p;
  };
  const remain = p => {
    if (p.def.id === 'lookalikes') {
      let c = p.hidden, b = p.hiddenBytes;
      for (const g of p.groups) g.items.forEach((it, i) => { if (i !== g.best) { c++; b += it.bytes } });
      return { count: c, bytes: b };
    }
    return { count: p.items.length + p.hidden, bytes: p.items.reduce((a, it) => a + it.bytes, 0) + p.hiddenBytes };
  };
  const selected = p => {
    let c = p.hiddenSel ? p.hidden : 0, b = p.hiddenSel ? p.hiddenBytes : 0;
    for (const it of (p.def.id === 'lookalikes' ? p.groups.flatMap(g => g.items) : p.items)) if (it.sel) { c++; b += it.bytes }
    return { count: c, bytes: b };
  };
  const saving = p => { const r = remain(p); return p.def.shrink ? r.bytes / 2 : r.bytes };
  const reclaimable = () => S.piles.reduce((a, p) => a + saving(p), 0);

  const reset = (f = 1, rangeId = 'all') => {
    const now = new Date();
    S = {
      f, range: rangeId, piles: DEFS.map(d => makePile(d, f)), scanned: Math.round(SCANNED * f),
      total: S ? S.total : FREED_BEFORE, scanning: false,
      memories: MEMORIES.map(([k, seed, ago], i) => ({ k, seed, bytes: (3.1 + i * .43) * MB, date: new Date(now.getFullYear() - ago, now.getMonth(), now.getDate()) })),
    };
  };
  reset();
  const pileById = id => S.piles.find(p => p.def.id === id);

  /* ======================================================================
     Home screen
     ====================================================================== */
  const tilesEl = $('#tiles');
  const heroCard = $('#hero-card');
  // A cover for each pile: one of its own photos, as in the app.
  const cover = p => {
    const it = p.def.id === 'lookalikes' ? p.groups[0]?.items[p.groups[0].best] : p.items[0];
    if (!it) return icon(p.def.icon);
    return `<span class="ph${it.fx ? ' ' + it.fx : ''}">${it.shot ? shot(it.shot, it.seed) : scene(it.k, it.seed, it.v || 0)}</span>`;
  };
  const statText = (p, k = 1) => {
    const n = plural(Math.round(remain(p).count * k), ...p.def.unit);
    if (!p.def.shrink) return n;
    return p.def.id === 'live' ? `${n} to make still` : `${n} to shrink`;
  };
  const renderTiles = (loading = new Set()) => {
    tilesEl.innerHTML = S.piles.map((p, i) => {
      const busy = loading.has(p.def.id);
      return `${i ? '<div class="rowdiv pile-div"></div>' : ''}<button type="button" class="pile press${busy ? ' loading' : ''}" data-go="${p.def.id}" data-pile="${p.def.id}"${busy ? ' aria-disabled="true"' : ''}>
        <span class="cov">${cover(p)}</span>
        <span class="tx"><span class="t-body nm">${p.def.title}</span><span class="t-foot c-muted meta">${busy ? '<span class="spin" aria-hidden="true"></span>Checking…' : ''}</span></span>
        <span class="t-sub amt"></span>
        ${icon('chevr', 'chev')}
      </button>`;
    }).join('');
    for (const p of S.piles) if (!loading.has(p.def.id)) paint(p);
  };
  const rowOf = p => $(`[data-pile="${p.def.id}"]`, tilesEl);
  const paint = p => {
    const t = rowOf(p);
    if (!t) return;
    const r = remain(p);
    t.classList.toggle('empty', !r.count);
    t.querySelector('.cov').innerHTML = cover(p);
    if (!r.count) {
      t.querySelector('.meta').innerHTML = `<span class="allclear">${icon('check')}All clear</span>`;
      t.querySelector('.amt').textContent = '';
      return;
    }
    t.querySelector('.meta').textContent = statText(p);
    t.querySelector('.amt').textContent = fmt(saving(p));
  };
  const setTile = (p, roll) => {
    const t = rowOf(p);
    if (!t) return;
    t.classList.remove('loading');
    t.removeAttribute('aria-disabled');
    const r = remain(p), save = saving(p);
    if (!roll || !r.count) { paint(p); return }
    t.querySelector('.cov').innerHTML = cover(p);
    tween(0, 1, 700, k => {
      t.querySelector('.meta').textContent = statText(p, k);
      t.querySelector('.amt').textContent = fmt(Math.max(1e6, save * k));
    }).then(() => paint(p));
  };

  const ring = { u: $('.ring .u'), rc: $('.ring .rc') };
  const drawRings = () => {
    const used = USED / TOTAL * 100, room = Math.min(used, reclaimable() / TOTAL * 100);
    const solid = Math.max(0, used - room);
    ring.u.setAttribute('stroke-dasharray', `${solid.toFixed(2)} 100`);
    ring.rc.setAttribute('stroke-dasharray', `${room.toFixed(2)} 100`);
    ring.rc.setAttribute('stroke-dashoffset', `${(-solid).toFixed(2)}`);
  };
  const words = { kicker: $('#kicker'), headline: $('#headline'), detail: $('#detail'), free: $('#free'), pct: $('#pct'), freed: $('#freed') };
  const readout = document.getElementById('readout'), readoutBar = document.getElementById('readout-bar');
  const setReadout = (html, f) => { if (readout) readout.innerHTML = html; readoutBar?.style.setProperty('--f', f) };
  const settleHome = (roll = false) => {
    const rec = reclaimable();
    words.pct.textContent = `${Math.round(USED / TOTAL * 100)}%`;
    words.free.textContent = `${fmt(TOTAL - USED)} free of ${fmt(TOTAL)}`;
    if (rec < 1e6) {
      words.kicker.textContent = 'Your library is';
      words.headline.textContent = 'All tidy';
      words.detail.textContent = `${num(S.scanned)} photos and videos checked`;
    } else {
      words.kicker.textContent = 'You can free up';
      words.detail.textContent = `Across ${num(S.scanned)} photos and videos`;
      const prev = parseFloat(words.headline.dataset.b || '0');
      if (roll) tween(prev, rec, 800, b => { words.headline.textContent = fmt(Math.max(b, 1e6)) });
      else words.headline.textContent = fmt(rec);
      words.headline.dataset.b = rec;
    }
    words.detail.hidden = false;
    const was = parseFloat(words.freed.dataset.b || '0');
    if (roll && was && S.total > was) tween(was, S.total, 800, b => { words.freed.textContent = fmt(b) });
    else words.freed.textContent = fmt(S.total);
    words.freed.dataset.b = S.total;
    drawRings();
    setReadout(rec < 1e6 ? 'The sample library is all tidy.' : `<b>${fmt(rec)}</b> ready to clear in the sample library`, 1);
    const range = RANGES.find(x => x[0] === S.range);
    $('#range-title').textContent = range[1];
    const m = S.memories.length;
    $('#mem-title').textContent = m ? plural(m, 'memory', 'memories') : 'All caught up';
  };

  // Compact title bar fades in once the large header scrolls away.
  const compact = $('.compact-bar', home);
  const sbBlur = $('.sb-blur', home);
  homeScroll.addEventListener('scroll', () => {
    const y = homeScroll.scrollTop;
    compact.classList.toggle('on', y > 36);
    sbBlur.classList.toggle('on', y > 2 && y <= 36);
  }, { passive: true });

  /* ---------- Scan ---------- */
  const scanbox = $('#scanbox'), storage = $('#storage'), pbar = $('#pbar'), dots = $$('#dots i'), stageEl = $('#stage'), scanPct = $('#scanpct');
  const STAGES = ['Reading your library', 'Checking photos on your iPhone', 'Finding look-alikes'];
  const DONE_AT = { screens: .34, expired: .46, videos: .56, live: .66, blurry: .82, lookalikes: 1 };
  let scanRaf = 0, scanResolve = null, started = false, io = null;
  const scanBtns = $$('.scan-btn', home), lastScanEl = $('#last-scan');
  let lastScan = Date.now() - 5 * 60e3;
  const rtf = new Intl.RelativeTimeFormat('en', { numeric: 'always' });
  const paintLastScan = (scanning = S.scanning) => {
    const mins = Math.floor((Date.now() - lastScan) / 60e3);
    lastScanEl.textContent = scanning ? 'Scanning now. Pull down any time to scan again.'
      : mins < 1 ? 'Scanned just now' : `Scanned ${rtf.format(-mins, 'minute')}`;
    for (const b of scanBtns) {
      b.classList.toggle('busy', scanning);
      if (b.tagName === 'BUTTON') { b.setAttribute('aria-label', scanning ? 'Scanning' : 'Scan again'); b.setAttribute('aria-disabled', String(scanning)) }
    }
  };
  setInterval(() => { if (!S.scanning) paintLastScan(false) }, 30e3);
  for (const b of scanBtns) b.addEventListener('click', () => {
    if (S.scanning || current !== 'home') return;
    haptic();
    started = true;
    io?.disconnect();
    homeScroll.scrollTo({ top: 0, behavior: still() ? 'auto' : 'smooth' });
    startScan(2200);
  });
  const scanFrame = (pct, loading) => {
    const step = pct < .3 ? 0 : pct < .72 ? 1 : 2;
    pbar.style.setProperty('--f', pct.toFixed(3));
    dots.forEach((d, i) => { d.className = i < step ? 'on' : i === step ? 'now' : '' });
    if (stageEl.textContent !== STAGES[step]) stageEl.textContent = STAGES[step];
    scanPct.textContent = `${Math.round(pct * 100)}%`;
    setReadout(`Scanning the sample library · <b>${Math.round(pct * 100)}%</b>`, pct);
    for (const id of [...loading]) if (pct >= DONE_AT[id]) { loading.delete(id); setTile(pileById(id), true) }
  };
  const finishScan = () => {
    if (!S.scanning) return;
    cancelAnimationFrame(scanRaf);
    S.scanning = false;
    heroCard.classList.remove('scanning');
    scanbox.hidden = true;
    storage.hidden = false;
    for (const p of S.piles) setTile(p, !still());
    settleHome(!still());
    lastScan = Date.now();
    paintLastScan(false);
    scanResolve?.();
  };
  const scanLook = () => {
    const loading = new Set(S.piles.map(p => p.def.id));
    renderTiles(loading);
    heroCard.classList.add('scanning');
    scanbox.hidden = false;
    storage.hidden = true;
    words.kicker.textContent = 'Looking for room';
    words.headline.textContent = 'Scanning';
    words.headline.dataset.b = '0';
    words.detail.hidden = true;
    ring.u.setAttribute('stroke-dasharray', `${(USED / TOTAL * 100).toFixed(2)} 100`);
    ring.rc.setAttribute('stroke-dasharray', '0 100');
    scanFrame(0, loading);
    paintLastScan(true);
    return loading;
  };
  const startScan = (dur = 3600) => new Promise(res => {
    S.scanning = true;
    scanResolve = res;
    const loading = scanLook();
    if (still()) { scanFrame(1, loading); finishScan(); return }
    const t0 = performance.now();
    const tick = now => {
      const t = Math.min(1, (now - t0) / dur);
      const pct = t < .5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
      scanFrame(pct, loading);
      if (t < 1) scanRaf = requestAnimationFrame(tick); else finishScan();
    };
    scanRaf = requestAnimationFrame(tick);
  });

  /* ======================================================================
     Navigation: zoom from a tile into a pile, back to Home
     ====================================================================== */
  const views = { home };
  let current = 'home';
  const picker = document.getElementById('picker');
  const updatePicker = () => {
    if (!picker) return;
    for (const b of picker.querySelectorAll('button')) b.setAttribute('aria-current', String(b.dataset.go === current));
    const on = picker.querySelector('[aria-current="true"]');
    if (on) picker.scrollTo({ left: on.offsetLeft - picker.clientWidth / 2 + on.offsetWidth / 2, behavior: still() ? 'auto' : 'smooth' });
  };
  const originOf = id => id === 'deck' ? $('.memories', home) : $(`[data-pile="${id}"]`, tilesEl);
  const rectIn = node => {
    let t = 0, l = 0, n = node;
    while (n && n !== homeScroll) { t += n.offsetTop; l += n.offsetLeft; n = n.offsetParent }
    return { t: t - homeScroll.scrollTop, l, w: node.offsetWidth, h: node.offsetHeight };
  };
  const insetOf = (r, rad = 20) => `inset(${r.t.toFixed(1)}px ${(W - r.l - r.w).toFixed(1)}px ${(H - r.t - r.h).toFixed(1)}px ${r.l.toFixed(1)}px round ${rad}px)`;
  const FULL = 'inset(0px 0px 0px 0px round 55px)';
  const reveal = node => {
    const r = rectIn(node);
    if (r.t < 110 || r.t + r.h > H - 40) homeScroll.scrollTop = Math.max(0, homeScroll.scrollTop + r.t - 300);
  };

  const push = async id => {
    if (!started) { started = true; io?.disconnect(); S.scanning = true }
    if (S.scanning) finishScan();
    const v = viewFor(id);
    if (!v) return;
    const from = originOf(id);
    if (from) reveal(from);
    const r = from ? rectIn(from) : null;
    v.hidden = false;
    v.inert = false;
    v.querySelector('.scroll')?.scrollTo(0, 0);
    v.querySelector('.navbar')?.classList.remove('solid');
    v.onShow?.();
    home.classList.remove('back');
    home.classList.add('under');
    home.inert = true;
    current = id;
    updatePicker();
    if (still() || !r) return;
    const a = v.animate([{ clipPath: insetOf(r, id === 'deck' ? 16 : 10) }, { clipPath: FULL }], { duration: 620, easing: ease('entrance') });
    v.animate([{ opacity: .35 }, { opacity: 1 }], { duration: 240, easing: 'ease-out' });
    await a.finished.catch(() => {});
  };
  const pop = async () => {
    const id = current, v = views[id];
    if (id === 'home' || !v) return;
    v.onHide?.();
    const from = originOf(id);
    home.classList.add('back');
    home.classList.remove('under');
    home.inert = false;
    current = 'home';
    updatePicker();
    if (!still() && from) {
      const r = rectIn(from);
      const visible = r.t + r.h > 60 && r.t < H - 20;
      const a = visible
        ? v.animate([{ clipPath: FULL, opacity: 1 }, { clipPath: insetOf(r, id === 'deck' ? 16 : 10), opacity: .2 }], { duration: 440, easing: ease('snappy'), fill: 'forwards' })
        : v.animate([{ transform: 'none' }, { transform: `translateX(${W}px)` }], { duration: 380, easing: ease('entrance'), fill: 'forwards' });
      await a.finished.catch(() => {});
    }
    v.hidden = true;
    v.inert = true;
    v.getAnimations().forEach(a => a.cancel());
  };

  // One request at a time; the newest one wins.
  let want = null, busy = false;
  const goTo = target => { want = target; run() };
  const run = async () => {
    if (busy) return;
    busy = true;
    try {
      while (want !== null) {
        const t = want;
        if (alertBox.open) closeAlert(false);
        if (peek.open) closePeek();
        if (rangeSheet.open && t !== current) await closeSheet(rangeSheet);
        if (t === 'done') {
          if (current !== 'lookalikes') { if (current !== 'home') await pop(); if (want !== t) continue; await push('lookalikes'); if (want !== t) continue; await wait(300) }
          if (!doneSheet.open && want === t) await openDone(preview());
          if (want === t) want = null;
          continue;
        }
        if (doneSheet.open) { await closeSheet(doneSheet); continue }
        if (t === current) { want = null; continue }
        if (current !== 'home') { await pop(); continue }
        await push(t);
        if (want === t) want = null;
      }
    } finally { busy = false }
  };

  /* ======================================================================
     Shared pieces of the pushed screens
     ====================================================================== */
  const navbar = (title, right = '', inline = false) => `<div class="navbar${inline ? ' inline' : ''}">
      <button class="glass ic press" type="button" data-back aria-label="Back">${icon('chevl')}</button>
      <span class="title" aria-hidden="true">${title}</span>${right}</div>`;
  const watchTitle = v => {
    const sc = v.querySelector('.scroll'), nb = v.querySelector('.navbar');
    sc?.addEventListener('scroll', () => nb.classList.toggle('solid', sc.scrollTop > 44), { passive: true });
  };
  const confirmBar = extra => `<div class="confirm">
      <div class="tx"><span class="t-head mono" data-count>0 selected</span><span class="t-cap c-muted" data-sub></span></div>
      ${extra ? `<button class="ipill neutral press" type="button" data-shrink>${extra}</button>` : ''}
      <button class="ipill danger press" type="button" data-delete>Delete</button>
    </div>`;
  const updateConfirm = (v, p) => {
    const s = selected(p);
    v.querySelector('[data-count]').textContent = `${num(s.count)} selected`;
    v.querySelector('[data-sub]').textContent = s.count ? `${fmt(s.bytes)} · kept in Recently Deleted for 30 days` : 'Nothing selected';
    const del = v.querySelector('[data-delete]');
    del.disabled = !s.count;
    del.className = `ipill press ${s.count ? 'danger' : 'neutral'}`;
    const sh = v.querySelector('[data-shrink]');
    if (sh) sh.disabled = !s.count;
    const all = v.querySelector('[data-all]');
    if (all) all.textContent = s.count === remain(p).count ? 'Clear' : 'Select all';
  };
  const thumb = (it, cls = '') => {
    const art = it.shot ? shot(it.shot, it.seed) : scene(it.k, it.seed, it.v || 0);
    const dur = it.dur ? `${Math.floor(it.dur / 60)}:${String(it.dur % 60).padStart(2, '0')}` : '';
    return `<button type="button" class="th${it.sel ? ' sel' : ''}${cls}" data-id="${it.id}" aria-pressed="${it.sel}" aria-label="${it.label || 'Photo'}">
      <span class="ph${it.fx ? ' ' + it.fx : ''}">${art}</span>
      <span class="tick">${icon('check')}</span>
      <span class="badges">${it.best ? '<span class="badge best">Best</span>' : ''}${dur ? `<span class="badge">${icon('play')}${dur}</span>` : ''}${it.live ? `<span class="badge">${icon('live')}LIVE</span>` : ''}</span>
      ${it.showSize ? `<span class="badge size">${fmt(it.bytes)}</span>` : ''}
    </button>`;
  };

  // Hold a thumbnail to look closer (and to play a video).
  const peek = { el: null, open: false, timer: 0, fired: false };
  peek.el = el('<div class="peek" aria-hidden="true"><div class="pic"><span class="ph"></span><span class="prog"><i></i></span></div></div>');
  ios.append(peek.el);
  const openPeek = (it) => {
    peek.open = true;
    peek.el.querySelector('.ph').innerHTML = it.shot ? shot(it.shot, it.seed) : scene(it.k, it.seed, it.v || 0);
    peek.el.querySelector('.ph').className = `ph${it.fx ? ' ' + it.fx : ''}`;
    peek.el.classList.toggle('video', !!it.dur);
    peek.el.classList.add('open');
    if (it.dur) requestAnimationFrame(() => requestAnimationFrame(() => peek.el.classList.add('play')));
    haptic(12);
  };
  const closePeek = () => { peek.open = false; peek.el.classList.remove('open', 'play') };
  // Letting go anywhere ends the closer look, and the tap that follows a hold does not toggle the photo.
  addEventListener('pointerup', () => { if (peek.open) closePeek(); setTimeout(() => { peek.fired = false }, 60) });
  addEventListener('pointercancel', () => { if (peek.open) closePeek() });
  const holdable = (v, find) => {
    v.addEventListener('pointerdown', e => {
      const b = e.target.closest('.th');
      if (!b) return;
      peek.fired = false;
      clearTimeout(peek.timer);
      peek.timer = setTimeout(() => { peek.fired = true; const it = find(b.dataset.id); if (it) openPeek(it) }, 480);
    });
    const end = () => clearTimeout(peek.timer);
    v.addEventListener('pointerup', end);
    v.addEventListener('pointercancel', end);
    v.addEventListener('pointerleave', end);
    v.addEventListener('contextmenu', e => { if (e.target.closest('.th')) e.preventDefault() });
  };

  /* ---------- Look-alikes (GroupReviewView) ---------- */
  const buildLookalikes = () => {
    const p = pileById('lookalikes');
    const v = el(`<section class="view" data-view="lookalikes" aria-label="Look-alikes" hidden>
      ${navbar('Look-alikes')}
      <div class="scroll"><div class="big-title" role="heading" aria-level="2">Look-alikes</div>
        <div class="col" style="padding-top:8px;padding-bottom:150px">
          <p class="t-sub explain" style="margin:0">Roomy keeps the sharpest, best-looking shot in each set and never touches favourites. Tap any photo to change what's kept. Hold to look closer.</p>
          <div data-groups style="display:contents"></div>
        </div></div>
      ${confirmBar('')}
    </section>`);
    const draw = () => {
      v.querySelector('[data-groups]').innerHTML = p.groups.map(g => {
        const n = g.items.length;
        const label = g.type === 'burst' ? `Burst of ${n}` : g.type === 'video' ? `${n} similar videos` : `${n} look-alike photos`;
        const sel = g.items.reduce((a, it) => a + (it.sel ? it.bytes : 0), 0);
        return `<div class="i-card group" data-g="${g.id}">
          <div class="hd"><div class="tx"><span class="t-head">${label}</span><span class="t-foot c-muted">${dateLabel(g.date)} at ${timeLabel(g.date)}</span></div><span class="t-head mono" data-gb>${fmt(sel)}</span></div>
          <div class="thumbs">${g.items.map((it, i) => thumb({ ...it, best: i === g.best, label: `${label}, photo ${i + 1}${i === g.best ? ', best shot' : ''}` })).join('')}</div>
        </div>`;
      }).join('') + (p.hidden ? `<p class="t-foot c-muted" style="text-align:center;margin:4px 0 0">${plural(p.hidden, 'more extra', 'more extras')} in other sets, ${fmt(p.hiddenBytes)}</p>` : '');
      updateConfirm(v, p);
    };
    const find = id => { for (const g of p.groups) for (const it of g.items) if (it.id === id) return it };
    v.addEventListener('click', e => {
      const b = e.target.closest('.th');
      if (!b || peek.fired) { peek.fired = false; return }
      const g = p.groups.find(x => x.id === b.closest('[data-g]').dataset.g), it = find(b.dataset.id);
      it.sel = !it.sel;
      if (g.items.every(x => x.sel)) {
        it.sel = false; // keep at least one in every set
        b.animate([{ transform: 'translateX(0)' }, { transform: 'translateX(-5px)' }, { transform: 'translateX(4px)' }, { transform: 'translateX(0)' }], { duration: 260 });
        haptic([6, 40, 6]);
        return;
      }
      haptic();
      b.classList.toggle('sel', it.sel);
      b.setAttribute('aria-pressed', it.sel);
      b.closest('[data-g]').querySelector('[data-gb]').textContent = fmt(g.items.reduce((a, x) => a + (x.sel ? x.bytes : 0), 0));
      updateConfirm(v, p);
    });
    holdable(v, find);
    v.querySelector('[data-delete]').addEventListener('click', () => askDelete(p));
    v.redraw = draw;
    v.onShow = draw;
    draw();
    watchTitle(v);
    return v;
  };

  /* ---------- Piles (PileReviewView) ---------- */
  const buildPile = id => {
    const p = pileById(id), d = p.def;
    const v = el(`<section class="view" data-view="${id}" aria-label="${d.title}" hidden>
      ${navbar(d.title, `<button class="glass link press" type="button" data-all>Select all</button>`)}
      <div class="scroll"><div class="big-title" role="heading" aria-level="2">${d.title}</div>
        <div class="col" style="padding-top:8px;padding-bottom:150px">
          <p class="t-sub explain" style="margin:0">${d.explain}</p>
          ${d.legend ? '<div class="chips" data-legend></div>' : ''}
          <div class="grid3" data-grid></div>
          <p class="t-foot c-muted" data-more style="text-align:center;margin:4px 0 0"></p>
        </div></div>
      ${confirmBar(d.shrink)}
    </section>`);
    const draw = () => {
      v.querySelector('[data-grid]').innerHTML = p.items.map(it => thumb({ ...it, showSize: id === 'videos' }, d.smart ? ' dimmable' : '')).join('');
      v.querySelector('[data-more]').textContent = p.hidden ? `and ${plural(p.hidden, 'more', 'more')}` : '';
      if (d.legend) {
        const counts = {};
        for (const it of p.items) counts[it.kind] = (counts[it.kind] || 0) + 1;
        for (const [k, c] of Object.entries(p.hiddenLegend)) counts[k] = (counts[k] || 0) + (p.hidden ? c : 0);
        v.querySelector('[data-legend]').innerHTML = LEGEND.filter(([k]) => counts[k]).map(([k, label]) => `<span>${label} <b>${counts[k]}</b></span>`).join('');
      }
      updateConfirm(v, p);
    };
    const find = x => p.items.find(it => it.id === x);
    v.addEventListener('click', e => {
      if (e.target.closest('[data-all]')) {
        const all = selected(p).count === remain(p).count;
        p.items.forEach(it => { it.sel = !all });
        p.hiddenSel = !all;
        haptic();
        draw();
        return;
      }
      const b = e.target.closest('.th');
      if (!b || peek.fired) { peek.fired = false; return }
      const it = find(b.dataset.id);
      it.sel = !it.sel;
      haptic();
      b.classList.toggle('sel', it.sel);
      b.setAttribute('aria-pressed', it.sel);
      updateConfirm(v, p);
    });
    holdable(v, find);
    v.querySelector('[data-delete]').addEventListener('click', () => askDelete(p));
    v.querySelector('[data-shrink]')?.addEventListener('click', () => shrink(p));
    v.redraw = draw;
    v.onShow = draw;
    draw();
    watchTitle(v);
    return v;
  };

  /* ---------- On this day (DeckView) ---------- */
  const buildDeck = () => {
    const v = el(`<section class="view" data-view="deck" aria-label="On this day" hidden>
      ${navbar('On this day', '', true)}
      <div class="deck">
        <div class="hd t-sub"><b data-pos></b><span data-date></span></div>
        <div class="cards" tabindex="0" role="group" aria-roledescription="photo deck" aria-label="Photos from this day. Left arrow marks a photo for deleting, right arrow keeps it, up arrow makes it a favourite."></div>
        <div class="controls">
          <button class="rb sm undo press" type="button" data-act="undo" aria-label="Undo">${icon('undo')}</button>
          <button class="rb press" type="button" data-act="del" aria-label="Delete">${icon('x')}</button>
          <button class="rb sm fav press" type="button" data-act="fav" aria-label="Favourite">${icon('heart')}</button>
          <button class="rb keep press" type="button" data-act="keep" aria-label="Keep">${icon('check')}</button>
        </div>
        <button class="ibtn review press" type="button" data-review tabindex="-1">Review</button>
        <div class="deck-end" hidden><span class="i-tile">${icon('check')}</span><span class="serif-title">That's the whole deck</span><span class="t-sub c-muted" data-endtext></span></div>
      </div>
    </section>`);
    const deck = v.querySelector('.deck'), cards = v.querySelector('.cards'), end = v.querySelector('.deck-end');
    let pos = 0, history = [], touched = false;
    const marked = () => history.filter(h => h.a === 'del').map(h => S.memories[h.i]);
    const cardEl = (m, i) => el(`<div class="dcard" data-i="${i}">
        <span class="ph">${scene(m.k, m.seed)}</span>
        <span class="when">${plural(new Date().getFullYear() - m.date.getFullYear(), 'year ago', 'years ago')}<small>${dateLabel(m.date)}</small></span>
        <span class="stamp del">${icon('trashf')}Delete</span><span class="stamp keep">${icon('check')}Keep</span><span class="stamp fav">${icon('heartf')}Favourite</span>
      </div>`);
    const layout = () => {
      const list = [...cards.children];
      list.forEach((c, k) => { c.className = `dcard${k === 1 ? ' d1' : k === 2 ? ' d2' : ''}`; c.style.zIndex = 10 - k; c.style.transform = ''; c.setAttribute('aria-hidden', k ? 'true' : 'false') });
    };
    const fill = () => {
      while (cards.children.length < 3 && pos + cards.children.length < S.memories.length) {
        const i = pos + cards.children.length, c = cardEl(S.memories[i], i);
        c.style.opacity = '0';
        cards.append(c);
        requestAnimationFrame(() => { c.style.opacity = '' });
      }
      layout();
    };
    const sync = () => {
      const total = S.memories.length, m = S.memories[pos];
      v.querySelector('[data-pos]').textContent = total ? `${Math.min(pos + 1, total)} of ${total}` : '';
      v.querySelector('[data-date]').textContent = m ? dateLabel(m.date) : '';
      const mk = marked();
      deck.classList.toggle('marked', mk.length > 0);
      const rv = v.querySelector('[data-review]');
      rv.textContent = `Review ${mk.length} marked · ${fmt(mk.reduce((a, x) => a + x.bytes, 0))}`;
      rv.tabIndex = mk.length ? 0 : -1;
      v.querySelector('[data-act="undo"]').disabled = !history.length;
      const done = pos >= total;
      end.hidden = !done;
      v.querySelector('.controls').style.visibility = done ? 'hidden' : '';
      v.querySelector('[data-endtext]').textContent = mk.length ? 'Review what you marked to make the room.' : 'You kept everything. Nice.';
    };
    const redraw = () => { cards.textContent = ''; fill(); sync() };
    const stamps = (c, dx, dy) => {
      c.querySelector('.stamp.del').style.opacity = Math.max(0, Math.min(1, -dx / 100));
      c.querySelector('.stamp.keep').style.opacity = Math.max(0, Math.min(1, dx / 100));
      c.querySelector('.stamp.fav').style.opacity = Math.max(0, Math.min(1, -dy / 110));
    };
    const decide = async (a, from) => {
      if (pos >= S.memories.length) return;
      touched = true;
      const c = cards.firstElementChild;
      history.push({ i: pos, a });
      haptic(a === 'del' ? 14 : 8);
      const dx = a === 'del' ? -1 : a === 'keep' ? 1 : 0;
      const tx = dx * 620, ty = a === 'fav' ? -1000 : (from?.dy || 0) + 40, rot = dx * 18;
      stamps(c, dx * 200, a === 'fav' ? -200 : 0);
      c.classList.add('dragging');
      pos++;
      const next = cards.children[1];
      if (next) { next.className = 'dcard'; next.style.zIndex = 9 }
      if (still()) c.remove();
      else {
        await c.animate([{ transform: c.style.transform || 'none' }, { transform: `translate(${tx}px, ${ty}px) rotate(${rot}deg)` }], { duration: 260, easing: 'cubic-bezier(.3,0,.8,.6)', fill: 'forwards' }).finished.catch(() => {});
        c.remove();
      }
      fill();
      sync();
    };
    const undo = () => {
      const last = history.pop();
      if (!last) return;
      pos = last.i;
      cards.textContent = '';
      fill();
      const c = cards.firstElementChild;
      const dx = last.a === 'del' ? -1 : last.a === 'keep' ? 1 : 0;
      if (c && !still()) c.animate([{ transform: `translate(${dx * 420}px, ${last.a === 'fav' ? -500 : 30}px) rotate(${dx * 14}deg)` }, { transform: 'none' }], { duration: 560, easing: ease('spring') });
      haptic();
      sync();
    };
    // Dragging with the same thresholds as the app.
    let drag = null;
    cards.addEventListener('pointerdown', e => {
      const c = e.target.closest('.dcard');
      if (!c || c !== cards.firstElementChild || pos >= S.memories.length) return;
      touched = true;
      c.getAnimations().forEach(a => a.cancel());
      drag = { c, x: e.clientX, y: e.clientY, s: scale(), dx: 0, dy: 0, t: performance.now(), vx: 0, vy: 0 };
      c.setPointerCapture(e.pointerId);
      c.classList.add('dragging');
    });
    cards.addEventListener('pointermove', e => {
      if (!drag) return;
      const dx = (e.clientX - drag.x) / drag.s, dy = (e.clientY - drag.y) / drag.s, now = performance.now(), dt = Math.max(1, now - drag.t);
      drag.vx = (dx - drag.dx) / dt; drag.vy = (dy - drag.dy) / dt;
      drag.dx = dx; drag.dy = dy; drag.t = now;
      drag.c.style.transform = `translate(${dx}px, ${dy}px) rotate(${dx / 22}deg)`;
      stamps(drag.c, dx, dy);
      const nx = cards.children[1];
      if (nx) {
        const k = Math.min(1, Math.max(Math.abs(dx), -dy, 0) / 110);
        nx.classList.add('dragging');
        nx.style.transform = `translateY(${14 * (1 - k)}px) scale(${.95 + .05 * k})`;
      }
    });
    const release = () => {
      if (!drag) return;
      const { c, dx, dy, vx, vy } = drag;
      drag = null;
      c.classList.remove('dragging');
      cards.children[1]?.classList.remove('dragging');
      const px = dx + vx * 200, py = dy + vy * 200;
      if (dx > 110 || px > 280) return decide('keep', { dy });
      if (dx < -110 || px < -280) return decide('del', { dy });
      if (dy < -130 || py < -320) return decide('fav', { dy });
      c.style.transform = '';
      stamps(c, 0, 0);
      const nx = cards.children[1];
      if (nx) nx.style.transform = '';
    };
    cards.addEventListener('pointerup', release);
    cards.addEventListener('pointercancel', release);
    cards.addEventListener('keydown', e => {
      const a = { ArrowLeft: 'del', ArrowRight: 'keep', ArrowUp: 'fav' }[e.key];
      if (a) { e.preventDefault(); decide(a) }
      else if (e.key === 'Backspace' || (e.key === 'z' && (e.metaKey || e.ctrlKey))) { e.preventDefault(); undo() }
    });
    v.querySelector('.controls').addEventListener('click', e => {
      const b = e.target.closest('[data-act]');
      if (!b) return;
      b.dataset.act === 'undo' ? undo() : decide(b.dataset.act);
    });
    v.querySelector('[data-review]').addEventListener('click', async () => {
      const mk = marked();
      if (!mk.length) return;
      const ok = await ask(`Allow “Roomy” to delete ${plural(mk.length, 'photo', 'photos')}?`);
      if (!ok) return;
      const bytes = mk.reduce((a, x) => a + x.bytes, 0);
      S.memories = S.memories.filter(m => !mk.includes(m));
      history = []; pos = 0;
      redraw();
      settleHome();
      await openDone({ bytes, count: mk.length, verb: 'clearing', noun: ['item', 'items'] });
    });
    // Show the gesture once when the chapter comes into view.
    v.hint = () => {
      if (touched || still() || pos >= S.memories.length) return;
      const c = cards.firstElementChild;
      if (!c) return;
      c.animate([{ transform: 'none' }, { transform: 'translate(64px, 4px) rotate(2.9deg)', offset: .45 }, { transform: 'none' }], { duration: 1300, easing: 'ease-in-out', delay: 500 });
      c.querySelector('.stamp.keep').animate([{ opacity: 0 }, { opacity: .64, offset: .45 }, { opacity: 0 }], { duration: 1300, easing: 'ease-in-out', delay: 500 });
    };
    v.onShow = () => { if (pos === 0 && !history.length) redraw(); setTimeout(() => current === 'deck' && v.hint(), 450) };
    v.reset = () => { pos = 0; history = []; touched = false; redraw() };
    redraw();
    return v;
  };

  const viewFor = id => {
    if (views[id]) return views[id];
    let v = null;
    if (id === 'lookalikes') v = buildLookalikes();
    else if (id === 'deck') v = buildDeck();
    else if (pileById(id)) v = buildPile(id);
    if (!v) return null;
    v.inert = true;
    viewsEl.append(v);
    return (views[id] = v);
  };

  /* ======================================================================
     Apple's delete prompt, the Done sheet and the scan range sheet
     ====================================================================== */
  const alertBox = { el: el(`<div class="alert" role="alertdialog" aria-modal="true" aria-labelledby="al-t"><div class="box"><div class="ttl" id="al-t"></div><div class="ab"><button type="button" data-no>Don’t Allow</button><button type="button" class="del" data-yes>Delete</button></div></div></div>`), open: false, res: null };
  ios.append(alertBox.el);
  const ask = title => new Promise(res => {
    alertBox.el.querySelector('.ttl').textContent = title;
    alertBox.open = true;
    alertBox.res = res;
    alertBox.el.classList.add('open');
    alertBox.el.querySelector('[data-yes]').focus({ preventScroll: true });
  });
  const closeAlert = ok => {
    alertBox.open = false;
    alertBox.el.classList.remove('open');
    const r = alertBox.res; alertBox.res = null; r?.(ok);
  };
  alertBox.el.addEventListener('click', e => {
    if (e.target.closest('[data-yes]')) { haptic(14); closeAlert(true) }
    else if (e.target.closest('[data-no]')) closeAlert(false);
  });

  const sheet = (cls, inner) => {
    const w = el(`<div class="sheetwrap" aria-hidden="true"><div class="dim"></div><div class="isheet ${cls}" role="dialog" aria-modal="true">${inner}</div></div>`);
    ios.append(w);
    return { w, open: false };
  };
  const openSheet = async (sh, behind) => {
    sh.open = true;
    sh.w.setAttribute('aria-hidden', 'false');
    sh.w.classList.add('open');
    if (behind) viewsEl.classList.add('behind');
    viewsEl.inert = true;
    await wait(480);
  };
  const closeSheet = async sh => {
    if (!sh.open) return;
    sh.open = false;
    sh.w.classList.remove('open');
    sh.w.setAttribute('aria-hidden', 'true');
    viewsEl.classList.remove('behind');
    viewsEl.inert = false;
    await wait(420);
  };

  const doneSheet = sheet('', `<span class="grab"></span><div class="done">
      <span class="sp"></span>
      <div class="done-ring"><svg class="r" viewBox="0 0 128 128"><circle class="tr" cx="64" cy="64" r="62"/><circle class="pr" cx="64" cy="64" r="62"/></svg><span class="tk">${icon('check')}</span></div>
      <span class="t-body c-muted">You made</span>
      <span class="amount" data-amount>0 MB</span>
      <span class="t-body c-muted" data-what></span>
      <span class="total">Total with Roomy <b data-total></b></span>
      <span class="sp"></span>
      <button class="ibtn press" type="button" data-done>Done</button>
    </div>`);
  let donePreview = false;
  const preview = () => { const s = selected(pileById('lookalikes')); return { bytes: s.bytes, count: s.count, verb: 'clearing', noun: ['item', 'items'], preview: true } };
  const openDone = async ({ bytes, count, verb, noun, preview: pv }) => {
    donePreview = !!pv;
    if (!pv) S.total += bytes;
    const w = doneSheet.w;
    w.querySelector('[data-what]').textContent = `of room by ${verb} ${plural(count, ...noun)}`;
    w.querySelector('[data-total]').textContent = fmt(pv ? S.total + bytes : S.total);
    const amount = w.querySelector('[data-amount]');
    const pr = w.querySelector('.pr'), tk = w.querySelector('.tk');
    w.getAnimations({ subtree: true }).forEach(a => a.cancel());
    amount.textContent = fmt(0);
    pr.style.strokeDashoffset = 389.6;
    tk.style.opacity = 0;
    await openSheet(doneSheet, true);
    w.querySelector('[data-done]').focus({ preventScroll: true });
    if (still()) { pr.style.strokeDashoffset = 0; tk.style.opacity = 1; tk.style.transform = 'none'; amount.textContent = fmt(bytes); return }
    pr.animate([{ strokeDashoffset: 389.6 }, { strokeDashoffset: 0 }], { duration: 700, easing: 'ease-in-out', fill: 'forwards' });
    tk.animate([{ opacity: 0, transform: 'scale(.3)' }, { opacity: 1, transform: 'none' }], { duration: 630, delay: 600, easing: ease('land'), fill: 'forwards' });
    setTimeout(() => haptic([10, 60, 18]), 650);
    tween(0, bytes, 900, b => { amount.textContent = fmt(Math.max(b, Math.min(bytes, 1e6))) });
  };
  doneSheet.w.querySelector('[data-done]').addEventListener('click', async () => {
    await closeSheet(doneSheet);
    goTo('home');
    if (!donePreview) setTimeout(() => {
      const t = $$('.pile', tilesEl).find(x => x.classList.contains('empty'));
      t?.classList.add('hint');
      setTimeout(() => t?.classList.remove('hint'), 3400);
    }, 500);
  });

  const askDelete = async p => {
    const s = selected(p);
    if (!s.count) return;
    const ok = await ask(`Allow “Roomy” to delete ${plural(s.count, p.def.noun.slice(0, -1), p.def.noun)}?`);
    if (!ok) return;
    apply(p);
    await openDone({ bytes: s.bytes, count: s.count, verb: 'clearing', noun: ['item', 'items'] });
  };
  const shrink = async p => {
    const s = selected(p);
    if (!s.count) return;
    haptic(12);
    apply(p);
    const stills = p.def.id === 'live';
    await openDone({ bytes: s.bytes / 2, count: s.count, verb: stills ? 'turning' : 'compressing', noun: stills ? ['Live Photo into a still', 'Live Photos into stills'] : ['video', 'videos'] });
  };
  // Remove what was cleared and refresh every number that depends on it.
  const apply = p => {
    if (p.def.id === 'lookalikes') {
      for (const g of p.groups) {
        const best = g.items[g.best];
        g.items = g.items.filter(it => !it.sel);
        g.best = Math.max(0, g.items.indexOf(best));
      }
      p.groups = p.groups.filter(g => g.items.length > 1);
    } else {
      p.items = p.items.filter(it => !it.sel);
    }
    if (p.hiddenSel) { p.hidden = 0; p.hiddenBytes = 0; p.hiddenLegend = {}; p.hiddenSel = false }
    views[p.def.id]?.redraw?.();
    setTile(p, false);
    settleHome(true);
  };

  // "Photos to scan" sheet.
  const rangeSheet = sheet('small', `<span class="grab"></span><div class="sheet-head">Photos to scan<button class="glass ic press" type="button" data-close aria-label="Close">${icon('x')}</button></div>
      <div class="form" role="radiogroup" aria-label="Photos to scan">${RANGES.map(([id, label]) => `<button type="button" role="radio" data-r="${id}" aria-checked="${id === 'all'}">${label}${icon('check')}</button>`).join('')}</div>
      <p class="t-foot form-foot">A shorter range scans faster. Roomy scans again when you change it.</p>`);
  $('#range-row').addEventListener('click', () => { if (!S.scanning) openSheet(rangeSheet, false) });
  rangeSheet.w.addEventListener('click', async e => {
    if (e.target.closest('[data-close]') || e.target.classList.contains('dim')) { closeSheet(rangeSheet); return }
    const b = e.target.closest('[data-r]');
    if (!b) return;
    rangeSheet.w.querySelectorAll('[data-r]').forEach(x => x.setAttribute('aria-checked', String(x === b)));
    haptic();
    const [id, , f] = RANGES.find(x => x[0] === b.dataset.r);
    await closeSheet(rangeSheet);
    if (id === S.range) return;
    rebuild(f, id);
    startScan(2200);
  });

  const rebuild = (f, id) => {
    const total = S.total;
    reset(f, id);
    S.total = total;
    for (const k of Object.keys(views)) if (k !== 'home') { views[k].remove(); delete views[k] }
    $('#range-title').textContent = RANGES.find(x => x[0] === id)[1];
  };

  /* ======================================================================
     Wiring
     ====================================================================== */
  ios.addEventListener('click', e => {
    const back = e.target.closest('[data-back]');
    if (back) { haptic(); goTo('home'); return }
    const go = e.target.closest('[data-go]');
    if (go && home.contains(go)) {
      if (go.classList.contains('loading')) return;
      haptic();
      goTo(go.dataset.go);
      return;
    }
    const sc = e.target.closest('[data-scroll]');
    if (sc) { document.getElementById(sc.dataset.scroll)?.scrollIntoView({ behavior: still() ? 'auto' : 'smooth' }); return }
    if (e.target.closest('[data-noop]')) toast('That part of the app opens in Roomy itself. This preview covers the clean-up screens.');
  });
  ios.addEventListener('keydown', e => {
    if (e.key !== 'Escape') return;
    if (alertBox.open) closeAlert(false);
    else if (rangeSheet.open) closeSheet(rangeSheet);
    else if (doneSheet.open) doneSheet.w.querySelector('[data-done]').click();
    else if (current !== 'home') goTo('home');
    else return;
    e.stopPropagation();
  });
  picker?.addEventListener('click', e => { const b = e.target.closest('[data-go]'); if (b) goTo(b.dataset.go) });
  document.getElementById('restart')?.addEventListener('click', async () => {
    want = null;
    if (alertBox.open) closeAlert(false);
    await closeSheet(doneSheet);
    await closeSheet(rangeSheet);
    if (current !== 'home') await pop();
    S = null;
    reset();
    for (const k of Object.keys(views)) if (k !== 'home') { views[k].remove(); delete views[k] }
    rangeSheet.w.querySelectorAll('[data-r]').forEach(x => x.setAttribute('aria-checked', String(x.dataset.r === 'all')));
    homeScroll.scrollTop = 0;
    startScan();
  });

  /* ---------- Chapters drive the phone as the page scrolls ---------- */
  const chapters = [...document.querySelectorAll('[data-chapter]')];
  let activeChapter = null, chTick = false;
  const syncChapter = () => {
    chTick = false;
    const mobile = matchMedia('(max-width: 900px)').matches;
    const line = innerHeight * (mobile ? .82 : .5);
    let pickCh = chapters[0];
    for (const c of chapters) if (c.getBoundingClientRect().top <= line) pickCh = c;
    if (pickCh === activeChapter) return;
    activeChapter = pickCh;
    for (const c of chapters) c.classList.toggle('active', c === pickCh);
    const target = pickCh.dataset.chapter;
    if (target === 'deck' && current === 'deck') views.deck?.hint();
    goTo(target);
  };
  addEventListener('scroll', () => { if (!chTick) { chTick = true; requestAnimationFrame(syncChapter) } }, { passive: true });
  addEventListener('resize', syncChapter, { passive: true });

  /* ---------- Start ---------- */
  renderTiles();
  for (const p of S.piles) setTile(p, false);
  settleHome();
  if (still()) { syncChapter(); return }
  // Show the scan as soon as the phone is on screen.
  scanLook();
  io = new IntersectionObserver(([en]) => {
    if (!en.isIntersecting || started) return;
    started = true;
    io.disconnect();
    setTimeout(() => startScan(), 500);
  }, { threshold: .35 });
  io.observe(device);
  syncChapter();
})();
