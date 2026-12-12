/* Roomy website: shared behaviour for every page. No dependencies, no tracking, no network requests. */
{
  // When the App Store listing is live, put its address here and every "Coming soon" button becomes a download link.
  const APP_STORE_URL = '';
  // The address people can write to for help. Shown on the support page once it's set.
  const SUPPORT_EMAIL = '';

  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const reduce = matchMedia('(prefers-reduced-motion: reduce)');
  const still = () => reduce.matches;
  const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const icon = (id, cls = '') => `<svg${cls ? ` class="${cls}"` : ''} aria-hidden="true"><use href="#i-${id}"/></svg>`;

  /* ---------- Toast ---------- */
  const toastEl = $('.toast');
  let toastTimer;
  const toast = msg => {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove('show'), 2800);
  };
  window.roomyToast = toast;

  /* ---------- App Store buttons ---------- */
  for (const b of $$('[data-store]')) {
    if (APP_STORE_URL) {
      const a = document.createElement('a');
      a.className = b.className;
      a.href = APP_STORE_URL;
      a.rel = 'noopener';
      a.innerHTML = b.classList.contains('store') && !b.closest('.paywall')
        ? `${icon('download')}<span>Download on the App Store</span>`
        : 'Download';
      b.replaceWith(a);
    } else {
      b.addEventListener('click', () => toast('Roomy isn’t on the App Store yet. It’s coming soon for iPhone and iPad.'));
    }
  }

  /* ---------- Support contact ---------- */
  const contactText = $('[data-contact-text]'), contactActions = $('[data-contact-actions]');
  if (SUPPORT_EMAIL && contactText && contactActions) {
    contactText.textContent = `Tell us what happened, and we'll help. Write to ${SUPPORT_EMAIL}.`;
    contactActions.innerHTML = `<a class="btn btn-primary" href="mailto:${esc(SUPPORT_EMAIL)}?subject=Roomy%20support">${icon('mail')}Email support</a>`;
  }

  /* ---------- Header: frosted bar and reading progress ---------- */
  const top = $('.top'), rail = $('.rail i');
  let ticking = false;
  const onScroll = () => {
    ticking = false;
    if (top) top.classList.toggle('scrolled', scrollY > 8);
    if (rail) {
      const max = document.documentElement.scrollHeight - innerHeight;
      rail.style.setProperty('--p', max > 0 ? Math.min(1, scrollY / max).toFixed(4) : 0);
    }
  };
  addEventListener('scroll', () => { if (!ticking) { ticking = true; requestAnimationFrame(onScroll) } }, { passive: true });
  addEventListener('resize', onScroll, { passive: true });
  onScroll();

  const menuBtn = $('.menu-btn');
  const sheet = $('#sheet');
  const setMenu = open => {
    if (!menuBtn || !sheet) return;
    sheet.classList.toggle('open', open);
    menuBtn.setAttribute('aria-expanded', String(open));
    menuBtn.innerHTML = icon(open ? 'x' : 'menu');
    menuBtn.setAttribute('aria-label', open ? 'Close menu' : 'Menu');
    if (open) sheet.querySelector('a')?.focus({ preventScroll: true });
  };
  menuBtn?.addEventListener('click', () => setMenu(!sheet.classList.contains('open')));
  sheet?.addEventListener('click', e => { if (e.target.closest('a')) setMenu(false) });
  addEventListener('keydown', e => { if (e.key === 'Escape' && sheet?.classList.contains('open')) { setMenu(false); menuBtn.focus() } });
  addEventListener('pointerdown', e => {
    if (sheet?.classList.contains('open') && !e.target.closest('#sheet, .menu-btn')) setMenu(false);
  });

  /* ---------- Reveal on scroll ---------- */
  const revealer = new IntersectionObserver(entries => {
    for (const en of entries) if (en.isIntersecting) { en.target.classList.add('in'); revealer.unobserve(en.target) }
  }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 });
  for (const el of $$('[data-reveal]')) revealer.observe(el);

  /* ---------- Light and dark ----------
     Follows the phone or computer until someone picks one. The pick is kept on this device only. */
  const root = document.documentElement;
  const sysDark = matchMedia('(prefers-color-scheme: dark)');
  const effective = () => root.dataset.theme || (sysDark.matches ? 'dark' : 'light');
  const metas = $$('meta[name="theme-color"]');
  const syncTheme = () => {
    const t = effective();
    for (const b of $$('[data-theme-toggle]')) {
      b.setAttribute('aria-label', t === 'dark' ? 'Use light theme' : 'Use dark theme');
    }
    // With a manual pick, both theme-color tags show the picked colour so the browser bar matches.
    if (root.dataset.theme) for (const m of metas) m.content = t === 'dark' ? '#0B0B0C' : '#F6F6F3';
  };
  for (const b of $$('[data-theme-toggle]')) b.addEventListener('click', () => {
    const next = effective() === 'dark' ? 'light' : 'dark';
    const apply = () => {
      if (next === (sysDark.matches ? 'dark' : 'light')) {
        delete root.dataset.theme;
        try { localStorage.removeItem('roomy-theme') } catch (e) {}
        metas.forEach((m, i) => { m.content = i ? '#0B0B0C' : '#F6F6F3' });
      } else {
        root.dataset.theme = next;
        try { localStorage.setItem('roomy-theme', next) } catch (e) {}
      }
      syncTheme();
    };
    // A soft cross-fade where the browser supports it; an instant switch everywhere else.
    if (document.startViewTransition && !still()) document.startViewTransition(apply); else apply();
  });
  sysDark.addEventListener('change', syncTheme);
  syncTheme();

  /* ---------- Feature index with live previews ---------- */
  const idx = $('#idx'), preview = $('#preview');
  if (idx && preview) {
    // Sample photos are drawn by tour.js, which loads after this file.
    const scene = (k, n) => (window.roomyScene ? window.roomyScene(k, n) : '');
    const now = new Date();
    const yr = now.getFullYear();
    const monthsShort = Array.from({ length: 12 }, (_, m) => new Date(yr, m, 1).toLocaleDateString('en-GB', { month: 'short' }));
    const monthCounts = [312, 248, 406, 289, 377, 521, 644, 498, 356, 402, 287, 472];
    const features = [
      { k: 'intro', n: 'A gentle first run', d: 'The first time you open Roomy, you practise the swipe on three drawn photos before it asks to see your library.', v: () =>
        `<div class="pvbox"><div class="selfie-fan practice">${['beach', 'flowers', 'sunset'].map((k, i) => `<span style="transform:translateX(${(i - 1) * 64}px) rotate(${(i - 1) * 8}deg);z-index:${i === 1 ? 2 : 1}">${scene(k, 4 + i * 5)}</span>`).join('')}</div><p class="pvcap">Left clears, right keeps. Nothing touches your photos.</p></div>` },
      { k: 'storage', n: 'Where your space goes', d: 'Tap the ring on Home to see what fills your iPhone, what your library is made of, year by year, and what Roomy can free.', v: () => {
        const seg = [['--st-photos', 'Photos to keep', 55.1], ['--mint', 'Roomy can free', 6.3], ['--st-other', 'Apps and system', 44.6], ['--st-free', 'Free', 22.0]];
        let at = 0;
        const arcs = seg.map(([c, , g]) => { const len = g / 128 * 100; const a = `<circle cx="60" cy="60" r="50" pathLength="100" style="stroke:var(${c})" stroke-dasharray="${Math.max(len - 1.2, .6).toFixed(2)} 100" stroke-dashoffset="${(-at).toFixed(2)}"/>`; at += len; return a }).join('');
        return `<div class="pvbox"><div class="stpv"><div class="dn"><svg viewBox="0 0 120 120" aria-hidden="true">${arcs}</svg><span><b>83%</b>used</span></div><ul>${seg.map(([c, n, g]) => `<li><i style="background:var(${c})"></i>${n}<em>${g < 10 ? g.toFixed(1) : Math.round(g)} GB</em></li>`).join('')}</ul></div><p class="pvcap">A sample 128 GB iPhone. In the app, tap a part to see what is in it.</p></div>`;
      } },
      { k: 'time', n: 'Time Machine', d: 'Swipe through any month or year, not only today.', v: () =>
        `<div class="pvbox"><div class="months">${monthsShort.map((m, i) => `<span class="${i === 6 ? 'on' : ''}">${m}<small>${monthCounts[i]}</small></span>`).join('')}</div><p class="pvcap">Pick a month and swipe through it.</p></div>` },
      { k: 'wrapped', n: 'Your year, wrapped', d: 'A short recap of your year in photos, ready to look back on or share.', v: () =>
        `<div class="wrapcard"><span class="k">Your ${yr} in photos</span><span class="big">4,812</span><p>photos and videos this year</p><div class="bars">${monthCounts.map(c => `<i style="height:${Math.round(c / 6.44)}%"></i>`).join('')}</div></div>` },
      { k: 'selfies', n: 'Selfies', d: 'Every selfie in one deck, so you can keep the good ones and clear the rest.', v: () =>
        `<div class="selfie-fan">${[0, 1, 2].map(i => `<span style="transform:translateX(${(i - 1) * 64}px) rotate(${(i - 1) * 8}deg);z-index:${i === 1 ? 2 : 1}">${scene('portrait', 11 + i * 7)}</span>`).join('')}</div>` },
      { k: 'range', n: 'Scan range', d: 'Scan the last month, three months, a year, or your whole library.', v: () =>
        `<div class="rangebox">${['Last month', 'Last 3 months', 'Last year', 'All time'].map((t, i) => `<div><span>${t}</span>${i === 3 ? icon('check') : ''}</div>`).join('')}</div>` },
      { k: 'keep', n: 'Keep forever', d: 'Hold a photo, tap the pin, and Roomy never suggests it again.', v: () =>
        `<div class="pvbox"><div class="pinrow">${['sunset:5', 'portrait:3', 'flowers:8'].map((x, i) => { const [k, s] = x.split(':'); return `<span class="p">${scene(k, +s)}${i === 1 ? `<span class="badge best">${icon('pin')}Kept</span>` : ''}</span>` }).join('')}</div><p class="pvcap">Favourites and hidden photos are never suggested either.</p></div>` },
      { k: 'widgets', n: 'Widgets', d: 'See the room you can make, your streak and On this day on your Home Screen.', v: () =>
        `<div class="wstack"><div class="wdg med"><div class="left">${icon('door', 'ic')}<span class="cap">You can make</span><span class="big">6.3 GB</span><span class="cap">of room</span><span class="sk">${icon('flamef')}12 day streak</span></div><div class="piles">${[['similar', 'Look-alikes', '214 · 1.6 GB'], ['video', 'Big videos', '23 · save 3.0 GB'], ['phone', 'Screenshots', '486 · 702 MB']].map(([i, t, s]) => `<div class="pr"><span class="q">${icon(i)}</span><span><b>${t}</b><span>${s}</span></span></div>`).join('')}</div></div></div>` },
      { k: 'icons', n: 'Two app icons', d: 'Pick the new icon or the Classic one in Settings.', v: () =>
        `<div class="iconpick">${[['logo', 'Roomy', true], ['logo-classic', 'Classic', false]].map(([id, name, on]) => `<div class="${on ? 'on' : ''}">${icon(id, 'ai')}<span>${name}</span>${on ? icon('checkc', 'pick') : '<i class="pick"></i>'}</div>`).join('')}</div>` },
      { k: 'siri', n: 'Siri and Shortcuts', d: 'Ask Siri, or add a Roomy step to your own shortcuts.', v: () =>
        `<div class="siri"><div class="wave" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i></div><span class="bub">Clean my screenshots in Roomy</span><span class="bub alt">Roomy found 61 old screenshots. Opening them now.</span></div>` },
      { k: 'cloud', n: 'iCloud plan check', d: 'After a clean-up, Roomy tells you when your photos fit a smaller iCloud plan.', v: () =>
        `<div class="cloudcard"><span class="icon-tile">${icon('cloud')}</span><p>Your photos now fit in 50 GB. You were on track for 200 GB.</p></div>` },
      { k: 'ipad', n: 'iPad', d: 'Roomy works on iPad too, with more room to see your photos.', v: () =>
        `<div class="ipad"><div class="s"><div><i class="m" style="width:60%"></i><i></i><i style="width:80%"></i><i class="m" style="width:50%"></i><i></i></div><div><div class="g">${Array.from({ length: 16 }, (_, i) => `<span>${scene(['sunset', 'beach', 'forest', 'city', 'food', 'mountains', 'flowers', 'coffee'][i % 8], i + 3)}</span>`).join('')}</div></div></div></div>` },
      { k: 'family', n: 'Family Sharing', d: 'Share Pro with up to 5 family members on the yearly or lifetime plan.', v: () =>
        `<div class="pvbox"><div class="fam">${['A', 'R', 'M', 'S', 'K', 'P'].map(c => `<span>${c}</span>`).join('')}</div><p class="pvcap">You and up to 5 family members.</p></div>` },
    ];
    idx.innerHTML = features.map((f, i) => `<li><button type="button" id="ft-${f.k}" aria-expanded="false" aria-controls="fp-${f.k}">
        <span class="n">${String(i + 1).padStart(2, '0')}</span>
        <span class="nm">${f.n}<small>${f.d}</small></span>
        ${icon('chevr', 'ar')}
      </button><div class="inline-prev" id="fp-${f.k}"><div></div></div></li>`).join('');
    preview.innerHTML = features.map(f => `<div class="pv" data-k="${f.k}"></div>`).join('');
    const filled = new Set();
    const fill = f => {
      if (filled.has(f.k)) return;
      filled.add(f.k);
      // Build each copy separately so the drawn photos' gradient ids stay unique on the page.
      $(`.pv[data-k="${f.k}"]`, preview).innerHTML = f.v();
      $(`#fp-${f.k} > div`).innerHTML = f.v();
    };
    let current = null;
    const open = (k, toggle) => {
      const f = features.find(x => x.k === k);
      if (!f) return;
      if (toggle && current === k && matchMedia('(max-width: 860px)').matches) k = null;
      current = k;
      if (k) fill(f);
      for (const x of features) {
        const on = x.k === k;
        $(`#ft-${x.k}`).setAttribute('aria-expanded', String(on));
        $(`#fp-${x.k}`).classList.toggle('on', on);
        $(`.pv[data-k="${x.k}"]`, preview).classList.toggle('on', on);
      }
    };
    idx.addEventListener('click', e => { const b = e.target.closest('button'); if (b) open(b.id.slice(3), true) });
    if (matchMedia('(hover: hover)').matches) {
      idx.addEventListener('pointerover', e => { const b = e.target.closest('button'); if (b && b.id.slice(3) !== current) open(b.id.slice(3)) });
    }
    idx.addEventListener('focusin', e => { const b = e.target.closest('button'); if (b && b.id.slice(3) !== current) open(b.id.slice(3)) });
    open('time');
  }

  /* ---------- Pricing, shaped like the paywall in the app ---------- */
  const plansEl = $('#plans'), seg = $('#region'), cta = $('#plan-cta'), renew = $('#renew');
  if (plansEl && seg) {
    const prices = {
      in: { m: '₹99', y: '₹499', l: '₹999', ym: 'About ₹42 a month. Save 58%.', offer: '₹299 for your first year',
        yCta: 'Get the launch price', yNote: '₹299 for your first year, then ₹499 a year. Renews automatically until you cancel.' },
      us: { m: '$4.99', y: '$19.99', l: '$39.99', ym: 'About $1.67 a month. Save 67%.', offer: '7-day free trial',
        yCta: 'Start free trial', yNote: '7 days free, then $19.99 a year. Renews automatically until you cancel.' },
    };
    let region = 'us', plan = 'y';
    const render = () => {
      const p = prices[region];
      const rows = [
        { id: 'y', name: 'Yearly', tag: 'Best value', dt: `${p.ym} ${p.offer}.`, pr: p.y },
        { id: 'm', name: 'Monthly', dt: 'Cancel anytime.', pr: p.m },
        { id: 'l', name: 'Lifetime', dt: 'Pay once. Includes Family Sharing.', pr: p.l },
      ];
      plansEl.innerHTML = rows.map(r => `<button type="button" class="plan" role="radio" aria-checked="${r.id === plan}" data-p="${r.id}" tabindex="${r.id === plan ? 0 : -1}">
          <span class="radio">${icon('check')}</span>
          <span class="tx"><span class="nm">${r.name}${r.tag ? `<span class="tag">${r.tag}</span>` : ''}</span><span class="dt">${r.dt}</span></span>
          <span class="pr">${r.pr}</span>
        </button>`).join('');
      words();
    };
    const words = () => {
      const p = prices[region];
      cta.textContent = plan === 'y' ? p.yCta : plan === 'm' ? 'Subscribe' : 'Buy once';
      renew.textContent = plan === 'y' ? p.yNote : plan === 'm' ? `${p.m} a month. Renews automatically until you cancel.` : `One payment of ${p.l}. No subscription.`;
    };
    const setPlan = (id, focus) => {
      plan = id;
      for (const b of $$('.plan', plansEl)) {
        const on = b.dataset.p === id;
        b.setAttribute('aria-checked', String(on));
        b.tabIndex = on ? 0 : -1;
        if (on && focus) b.focus();
      }
      words();
    };
    plansEl.addEventListener('click', e => { const b = e.target.closest('.plan'); if (b) setPlan(b.dataset.p) });
    plansEl.addEventListener('keydown', e => {
      const order = ['y', 'm', 'l'];
      const d = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key];
      if (!d) return;
      e.preventDefault();
      setPlan(order[(order.indexOf(plan) + d + 3) % 3], true);
    });
    const pick = r => {
      region = r;
      seg.dataset.i = r === 'us' ? 1 : 0;
      $$('button', seg).forEach(b => b.setAttribute('aria-pressed', String(b.dataset.r === r)));
      render();
    };
    seg.addEventListener('click', e => { const b = e.target.closest('button'); if (b) pick(b.dataset.r) });
    try {
      const tz = Intl.DateTimeFormat().resolvedOptions().timeZone || '';
      if (tz === 'Asia/Kolkata' || tz === 'Asia/Calcutta' || /-IN$/i.test(navigator.language)) region = 'in';
    } catch { /* keep the default */ }
    pick(region);
  }
}
