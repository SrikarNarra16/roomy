/* Roomy website. No dependencies, no tracking, no network requests. */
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
  const icon = (id, cls = '') => `<svg class="${cls}" aria-hidden="true"><use href="#i-${id}"/></svg>`;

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

  /* ---------- App Store buttons ---------- */
  for (const b of $$('[data-store]')) {
    if (APP_STORE_URL) {
      const a = document.createElement('a');
      a.className = b.className;
      a.href = APP_STORE_URL;
      a.rel = 'noopener';
      a.innerHTML = b.classList.contains('store')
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

  /* ---------- Header: frost line on scroll, menu sheet ---------- */
  const top = $('.top');
  const onScroll = () => top && top.classList.toggle('scrolled', scrollY > 8);
  addEventListener('scroll', onScroll, { passive: true });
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

  /* ---------- Cards: soft light that follows the pointer ---------- */
  document.addEventListener('pointermove', e => {
    const card = e.target.closest?.('.spot');
    if (!card) return;
    const r = card.getBoundingClientRect();
    card.style.setProperty('--mx', `${e.clientX - r.left}px`);
    card.style.setProperty('--my', `${e.clientY - r.top}px`);
  }, { passive: true });

  /* ---------- Sample "photos", drawn with gradients so the page loads nothing ---------- */
  const scenes = [
    { sky: ['#ffb88c', '#de6262'], sun: '#fff3c4', hills: ['#6b3f5e', '#33203f'] },
    { sky: ['#8fd3f4', '#c4f0d8'], sun: '#ffffff', hills: ['#4f9a7c', '#22574a'] },
    { sky: ['#a1c4fd', '#c2e9fb'], sun: '#ffffff', sea: ['#2f6f9f', '#f3dfb4'] },
    { sky: ['#0f2027', '#2c5364'], sun: '#f9f3d2', hills: ['#15262e', '#0a1418'], stars: true },
    { sky: ['#fbc2eb', '#a6c1ee'], sun: '#fff8f0', hills: ['#7a6fa8', '#4b4377'] },
    { sky: ['#dfe9f5', '#c4d3e6'], sun: '#ffffff', hills: ['#f7f9fc', '#aebdd2'] },
    { sky: ['#f6d365', '#fda085'], sun: '#fffbe6', hills: ['#3d5a40', '#24382a'] },
    { sky: ['#43cea2', '#185a9d'], sun: '#e6fff7', hills: ['#0f3443', '#08202a'] },
  ];
  const art = (n, v = 0) => {
    const s = scenes[n % scenes.length];
    const sx = 28 + ((n * 37) % 44) + v * 40, sy = 26 + ((n * 23) % 18) + v * 6;
    const layers = [
      `radial-gradient(circle at ${sx}% ${sy}%, ${s.sun} 0 7%, transparent 7.5%)`,
      `radial-gradient(circle at ${sx}% ${sy}%, ${s.sun}55 0, transparent 34%)`,
    ];
    if (s.stars) layers.push('radial-gradient(1px 1px at 20% 18%, #fff 50%, transparent 0)', 'radial-gradient(1px 1px at 70% 12%, #fff 50%, transparent 0)', 'radial-gradient(1.5px 1.5px at 84% 30%, #fff 50%, transparent 0)', 'radial-gradient(1px 1px at 40% 8%, #fff 50%, transparent 0)');
    if (s.sea) layers.push(`linear-gradient(180deg, transparent ${58 + v * 4}%, ${s.sea[0]} ${58 + v * 4}% ${74 + v * 3}%, ${s.sea[1]} ${74 + v * 3}%)`);
    else layers.push(
      `linear-gradient(${168 + v * 12}deg, transparent ${60 + v * 6}%, ${s.hills[0]} ${60.4 + v * 6}%)`,
      `linear-gradient(${196 - v * 10}deg, transparent ${69 - v * 3}%, ${s.hills[1]} ${69.4 - v * 3}%)`);
    layers.push(`linear-gradient(180deg, ${s.sky[0]}, ${s.sky[1]})`);
    return `background:${layers.join(',')}`;
  };

  /* ---------- Hero: phone arrives, ring fills, numbers count ---------- */
  const C = 2 * Math.PI * 44;
  const used = $('.ring .used'), free = $('.ring .free');
  if (free) free.style.strokeDasharray = `0 ${0.63 * C} 0 ${C}`;
  const countUp = el => {
    const to = parseFloat(el.dataset.count), dec = +(el.dataset.dec || 0), suf = el.dataset.suffix || '';
    if (still()) { el.textContent = to.toFixed(dec) + suf; return }
    const t0 = performance.now(), dur = 1500;
    const step = t => {
      const p = Math.min((t - t0) / dur, 1), e = 1 - (1 - p) ** 3;
      el.textContent = (to * e).toFixed(dec) + suf;
      if (p < 1) requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  };
  setTimeout(() => {
    if (used) used.style.strokeDasharray = `${0.63 * C} ${C}`;
    if (free) free.style.strokeDasharray = `0 ${0.63 * C} ${0.08 * C} ${C}`;
    $$('.hero [data-count]').forEach(countUp);
  }, still() ? 0 : 700);

  const stage = $('#stage'), phone = $('#phone');
  if (stage && phone && matchMedia('(pointer: fine)').matches) {
    stage.addEventListener('pointermove', e => {
      if (still()) return;
      const r = stage.getBoundingClientRect();
      const x = (e.clientX - r.left) / r.width - 0.5, y = (e.clientY - r.top) / r.height - 0.5;
      phone.style.setProperty('--ry', `${x * 16}deg`);
      phone.style.setProperty('--rx', `${-y * 10}deg`);
    });
    stage.addEventListener('pointerleave', () => { phone.style.setProperty('--ry', '0deg'); phone.style.setProperty('--rx', '0deg') });
  }

  /* ---------- Swipe deck demo ---------- */
  const pile = $('#pile');
  if (pile) {
    const now = new Date();
    const day = y => new Date(y, now.getMonth(), now.getDate()).toLocaleDateString(undefined, { day: 'numeric', month: 'short', year: 'numeric' });
    const y = now.getFullYear();
    const photos = [
      { n: 0, v: 0, when: day(y - 1), mb: 4.2 },
      { n: 0, v: .15, when: day(y - 1), mb: 3.9, note: 'Look-alike' },
      { n: 1, v: 0, when: day(y - 2), mb: 5.1 },
      { n: 3, v: 0, when: day(y - 2), mb: 2.8, blur: true, note: 'Blurry' },
      { n: 2, v: 0, when: day(y - 3), mb: 6.4 },
      { n: 6, v: 0, when: day(y - 4), mb: 4.6 },
    ];
    const end = $('#deck-end'), count = $('#deck-count');
    let stack, history;
    const cards = photos.map((p, i) => {
      const el = document.createElement('div');
      el.className = 'photo';
      el.dataset.i = i;
      el.setAttribute('aria-hidden', 'true');
      el.innerHTML = `<div class="art" style="${art(p.n, p.v)}${p.blur ? ';filter:blur(3px) brightness(.8)' : ''}"></div>
        <span class="stamp k">KEEP</span><span class="stamp x">DELETE</span>
        <div class="cap"><span>${esc(p.when)}${p.note ? ' · ' + esc(p.note) : ''}</span><span>${p.mb.toFixed(1)} MB</span></div>`;
      return el;
    });

    const layout = () => {
      stack.forEach((i, pos) => {
        const el = cards[i];
        el.style.setProperty('--d', Math.min(pos, 3));
        el.dataset.d = pos;
        el.style.zIndex = 50 - pos;
        el.style.display = '';
      });
      const marked = history.filter(h => h.a === 'del');
      const mb = marked.reduce((s, h) => s + photos[h.i].mb, 0);
      count.textContent = `${marked.length} marked · ${mb.toFixed(1)} MB`;
      end.classList.toggle('show', stack.length === 0);
      if (stack.length === 0) {
        $('#deck-end-title').textContent = marked.length ? `${mb.toFixed(1)} MB of room` : 'All kept';
        $('#deck-end-text').textContent = marked.length
          ? `${marked.length} ${marked.length === 1 ? 'photo' : 'photos'} marked. In Roomy you'd look them over, then confirm.`
          : 'Nothing marked. Roomy never deletes without you.';
        if (marked.length) confetti();
      }
    };

    const reset = () => {
      stack = photos.map((_, i) => i);
      history = [];
      pile.querySelectorAll('.photo').forEach(el => el.remove());
      for (const el of [...cards].reverse()) { el.style.transform = ''; el.style.opacity = ''; el.classList.remove('dragging'); stampsAt(el, 0, 0); pile.prepend(el) }
      pile.append(end);
      layout();
    };

    const stampsAt = (el, dx, dy) => {
      $('.stamp.k', el).style.opacity = Math.max(0, Math.min(dx / 110, 1));
      $('.stamp.x', el).style.opacity = Math.max(0, Math.min(-dx / 110, 1));
      el.style.boxShadow = dy < -60 && Math.abs(dx) < 70 ? '0 0 0 4px #2EE0B5' : '';
    };

    const decide = (a, dx = 0, dy = 0) => {
      if (!stack.length) return;
      const i = stack.shift();
      const el = cards[i];
      history.push({ i, a });
      const w = pile.clientWidth;
      const tx = a === 'keep' ? w * 1.6 : a === 'del' ? -w * 1.6 : dx;
      const ty = a === 'fav' ? -w * 1.8 : dy + 40;
      el.classList.remove('dragging');
      stampsAt(el, a === 'keep' ? 200 : a === 'del' ? -200 : 0, a === 'fav' ? -200 : 0);
      el.style.transition = 'transform .5s cubic-bezier(.3,.7,.3,1), opacity .5s';
      el.style.transform = `translate(${tx}px, ${ty}px) rotate(${a === 'fav' ? 0 : tx / 40}deg)`;
      el.style.opacity = '0';
      navigator.vibrate?.(8);
      setTimeout(() => { if (!stack.includes(i)) el.style.display = 'none' }, still() ? 0 : 480);
      layout();
      const label = { keep: 'Kept', del: 'Marked for deleting', fav: 'Added to favourites' }[a];
      pile.setAttribute('aria-label', `${label}. ${stack.length} left. Use the left arrow to mark for deleting, the right arrow to keep, and the up arrow to favourite.`);
    };

    const undo = () => {
      const last = history.pop();
      if (!last) return;
      const el = cards[last.i];
      stack.unshift(last.i);
      el.style.display = '';
      el.style.transition = 'none';
      void el.offsetWidth;
      el.style.transition = '';
      el.style.transform = '';
      el.style.opacity = '';
      stampsAt(el, 0, 0);
      layout();
    };

    // Dragging the top card
    let drag = null;
    pile.addEventListener('pointerdown', e => {
      const el = e.target.closest('.photo');
      if (!el || +el.dataset.d !== 0) return;
      drag = { el, x: e.clientX, y: e.clientY, dx: 0, dy: 0, buzzed: false, next: cards[stack[1]] };
      el.setPointerCapture(e.pointerId);
      el.classList.add('dragging');
      el.style.transition = 'none';
    });
    pile.addEventListener('pointermove', e => {
      if (!drag) return;
      drag.dx = e.clientX - drag.x;
      drag.dy = e.clientY - drag.y;
      drag.el.style.transform = `translate(${drag.dx}px, ${drag.dy}px) rotate(${drag.dx / 14}deg)`;
      stampsAt(drag.el, drag.dx, drag.dy);
      const p = Math.min(Math.hypot(drag.dx, drag.dy) / 140, 1);
      if (drag.next) { drag.next.style.transition = 'none'; drag.next.style.transform = `translateY(${14 * (1 - p)}px) scale(${0.95 + 0.05 * p})` }
      const past = Math.abs(drag.dx) > 110 || drag.dy < -120;
      if (past && !drag.buzzed) { navigator.vibrate?.(6); drag.buzzed = true }
      if (!past) drag.buzzed = false;
    });
    const release = () => {
      if (!drag) return;
      const { el, dx, dy, next } = drag;
      drag = null;
      if (next) { next.style.transition = ''; next.style.transform = '' }
      if (dx > 110) decide('keep', dx, dy);
      else if (dx < -110) decide('del', dx, dy);
      else if (dy < -120) decide('fav', dx, dy);
      else { el.classList.remove('dragging'); el.style.transition = ''; el.style.transform = ''; stampsAt(el, 0, 0) }
    };
    pile.addEventListener('pointerup', release);
    pile.addEventListener('pointercancel', release);

    pile.addEventListener('keydown', e => {
      const k = { ArrowLeft: 'del', ArrowRight: 'keep', ArrowUp: 'fav' }[e.key];
      if (k) { e.preventDefault(); decide(k) }
      else if (e.key === 'u' || e.key === 'U' || e.key === 'Backspace') { e.preventDefault(); undo() }
    });
    $$('.deck-btns [data-act]').forEach(b => b.addEventListener('click', () => {
      const a = b.dataset.act;
      a === 'undo' ? undo() : decide(a);
    }));
    $('#deck-reset')?.addEventListener('click', () => { reset(); pile.focus() });

    const confetti = () => {
      if (still()) return;
      const box = document.createElement('div');
      box.className = 'confetti';
      const colors = ['#2EE0B5', '#0E9B7B', '#0A7F64', '#E2F4EE', '#ffffff'];
      box.innerHTML = Array.from({ length: 36 }, (_, k) =>
        `<i style="left:${(k * 29) % 100}%;background:${colors[k % colors.length]};--x:${((k * 53) % 120) - 60}px;--r:${(k * 97) % 720}deg;animation-delay:${(k % 9) * 40}ms"></i>`).join('');
      end.append(box);
      setTimeout(() => box.remove(), 2200);
    };

    reset();
  }

  /* ---------- Smart piles explorer ---------- */
  const tabsEl = $('#tabs'), panelEl = $('#panels');
  if (tabsEl && panelEl) {
    const thumb = (n, v, extra = '', inner = '', style = '') => `<div class="thumb ${extra}" style="${style}"><div class="art" style="${art(n, v)}"></div>${inner}</div>`;
    const piles = [
      {
        id: 'similar', icon: 'similar', title: 'Look-alikes', sub: 'Keeps the best one',
        h: 'Look-alikes and bursts',
        p: 'Bursts, duplicates and near-identical shots, gathered into sets. Roomy keeps the best of each set and marks the rest for you to check.',
        how: [['Finds the matches', 'Apple’s Vision framework gives each photo a fingerprint of what’s in it. Shots taken close together with near-matching fingerprints go into one set.'],
              ['Picks the best shot', 'Sharpness, how good the shot looks and open eyes decide which one stays. Tap any other photo to keep it instead.']],
        viz: () => `<div class="grid6">${[0, 1, 2, 3, 4, 5].map(k => k === 2
          ? thumb(4, k * .07, 'best', `<span class="badge">${icon('star')}Best shot</span>`)
          : thumb(4, k * .07, 'out', `<span class="mark">${icon('x')}</span>`, `--i:${k}`)).join('')}</div>`,
      },
      {
        id: 'blurry', icon: 'aperture', title: 'Blurry and dark', sub: 'Shaky and too-dark shots',
        h: 'Blurry and dark',
        p: 'Shaky, out-of-focus and pocket shots, plus photos so dark there’s nothing to see.',
        how: [['Careful with blur', 'Roomy checks sharpness across the whole photo and in small sections, so a sharp subject on a soft background is left alone.'],
              ['Careful with dark', 'Only photos with almost no light at all are suggested. Night shots with lights in them stay.']],
        viz: () => `<div class="meter">${[
          [7, 'filter:blur(3px)', 14, 'Blurry', true],
          [3, 'filter:brightness(.12)', 6, 'Too dark', true],
          [1, '', 88, 'Sharp', false],
          [0, 'filter:blur(1.6px)', 26, 'Blurry', true],
        ].map(([n, f, w, t, low], k) => `<div class="meter-row" style="--i:${k}">
            <div class="thumb"><div class="art" style="${art(n)};${f}"></div></div>
            <div class="bar"><i class="${low ? 'low' : ''}" style="--w:${w}%;--i:${k}"></i></div>
            <span class="tag ${low ? 'red' : ''}">${t}</span></div>`).join('')}</div>`,
      },
      {
        id: 'screens', icon: 'phone', title: 'Screenshots', sub: 'All in one place',
        h: 'Screenshots',
        p: 'Every screenshot in one place, so you can clear the ones you’re done with in a few taps.',
        how: [['Kept apart', 'Screenshots are sorted away from your other photos, newest first.'],
              ['Small batches', 'Review 50 or fewer at a time. Never one giant delete you can’t check.']],
        viz: () => `<div class="shots">${[
          '<i class="w6"></i><div class="blk"></div><i></i><i class="w8"></i><i class="w4"></i>',
          '<i class="w4"></i><i></i><i class="w8"></i><i></i><i class="w6"></i><i></i><i class="w8"></i>',
          '<div class="blk" style="height:90px"></div><i class="w8"></i><i class="w4"></i>',
          '<i class="w6"></i><div class="blk" style="height:30px"></div><div class="blk" style="height:30px;margin-left:30%"></div><div class="blk" style="height:30px"></div>',
        ].map((h, k) => `<div class="shot" style="--i:${k}">${h}</div>`).join('')}</div>`,
      },
      {
        id: 'old', icon: 'clockx', title: 'Old screenshots', sub: 'Expired codes and tickets',
        h: 'Old screenshots',
        p: 'Codes, boarding passes, tickets, delivery updates and receipts that have done their job.',
        how: [['Reads the text, on your device', 'Roomy reads the words on each screenshot, right on your device, to work out what kind it is.'],
              ['Knows when they expire', 'Codes after a day, boarding passes and tickets after two weeks, deliveries and payment codes after a month, receipts after three months.']],
        viz: () => `<div class="shots" style="padding-bottom:22px">${[
          ['<i class="w6"></i><i class="w4"></i><div class="code">481 902</div><i class="w8" style="margin-top:10px"></i>', 'Code'],
          ['<i class="w8"></i><div class="blk" style="height:34px"></div><div class="qr"></div><i class="w6"></i>', 'Boarding pass'],
          ['<i class="w6"></i><div class="blk"></div><i class="w8"></i><i class="w4"></i>', 'Delivery'],
          ['<i class="w4"></i><i></i><i></i><i class="w8"></i><i></i><i class="w6"></i>', 'Receipt'],
        ].map(([h, l], k) => `<div class="shot" style="--i:${k}">${h}<span class="tag red lbl">${l}</span></div>`).join('')}</div>`,
      },
      {
        id: 'videos', icon: 'video', title: 'Big videos', sub: 'Delete or shrink',
        h: 'Big videos',
        p: 'Your largest videos first. Delete the ones you don’t need, or keep a smaller copy of the ones you do.',
        how: [['Biggest first', 'Sorted by size, with a player so you can watch each one before you decide.'],
              ['Shrink instead', 'Roomy saves a smaller copy in a more efficient format. Free includes 3 a day, and Pro has no limit.']],
        viz: () => `<div class="video-list">${[
          [2, 'Concert', '1.4 GB', '610 MB', 44],
          [6, 'Road trip', '920 MB', '410 MB', 45],
          [7, 'Birthday', '640 MB', '300 MB', 47],
        ].map(([n, t, a, b, w], k) => `<div class="vid">${thumb(n, 0)}<div><b><span>${t}</span><span><span class="before">${a}</span> → <span class="after">${b}</span></span></b><div class="bar"><i style="--w:${w}%;--i:${k}"></i></div></div></div>`).join('')}<p class="small" style="text-align:center">Sample sizes. Savings depend on each video.</p></div>`,
      },
      {
        id: 'live', icon: 'live', title: 'Live Photos', sub: 'Keep the still',
        h: 'Live Photos',
        p: 'Keep the photo and drop the moving part, when the moment doesn’t need it.',
        how: [['Same photo', 'You keep the still image exactly as it looks today.'],
              ['Room back', 'Each Live Photo carries a short video. Turning it into a still frees that space.']],
        viz: () => `<div class="live"><div class="frame stack"><div class="art" style="${art(1, .1)}"></div><i style="--i:1"></i><i style="--i:2"></i><i style="--i:3"></i><span class="lbl">${icon('live')}Live</span></div>
          <svg class="arrow" aria-hidden="true"><use href="#i-arrow"/></svg>
          <div class="frame"><div class="art" style="${art(1, .1)}"></div><span class="lbl">Photo</span></div></div>`,
      },
    ];

    tabsEl.innerHTML = piles.map((p, k) => `<button class="tab" role="tab" id="tab-${p.id}" aria-controls="panels" aria-selected="${k === 0}" tabindex="${k === 0 ? 0 : -1}">
      <span class="icon-tile">${icon(p.icon)}</span><span><b>${p.title}</b><small>${p.sub}</small></span></button>`).join('');
    panelEl.setAttribute('role', 'tabpanel');
    panelEl.classList.add('panel');

    const show = (k, focus) => {
      const p = piles[k];
      $$('.tab', tabsEl).forEach((t, j) => { t.setAttribute('aria-selected', String(j === k)); t.tabIndex = j === k ? 0 : -1 });
      if (focus) $$('.tab', tabsEl)[k].focus();
      panelEl.setAttribute('aria-labelledby', `tab-${p.id}`);
      panelEl.innerHTML = `<div class="visual" aria-hidden="true">${p.viz()}</div>
        <div class="enter"><h3 style="--i:0">${p.h}</h3><p class="muted" style="--i:1">${p.p}</p>
        <div class="how" style="--i:2">${p.how.map(([b, t]) => `<div><b>${b}</b><p>${t}</p></div>`).join('')}</div></div>`;
      const viz = $('.visual', panelEl);
      requestAnimationFrame(() => requestAnimationFrame(() => viz.classList.add('play')));
    };
    tabsEl.addEventListener('click', e => {
      const t = e.target.closest('.tab');
      if (t) show($$('.tab', tabsEl).indexOf(t));
    });
    tabsEl.addEventListener('keydown', e => {
      const tabs = $$('.tab', tabsEl), k = tabs.indexOf(document.activeElement);
      if (k < 0) return;
      const d = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key];
      if (d) { e.preventDefault(); show((k + d + tabs.length) % tabs.length, true) }
      if (e.key === 'Home') { e.preventDefault(); show(0, true) }
      if (e.key === 'End') { e.preventDefault(); show(tabs.length - 1, true) }
    });
    show(0);
    // Replay the first pile's animation when the explorer scrolls into view.
    const replay = new IntersectionObserver(en => {
      if (en[0].isIntersecting) { const v = $('.visual', panelEl); v.classList.remove('play'); requestAnimationFrame(() => requestAnimationFrame(() => v.classList.add('play'))); replay.disconnect() }
    }, { threshold: 0.35 });
    replay.observe(panelEl);
  }

  /* ---------- Time Machine months ---------- */
  const months = $('#months');
  if (months) {
    const d = new Date(), items = [];
    for (let k = 0; k < 18; k++) {
      const m = new Date(d.getFullYear(), d.getMonth() - k, 1);
      items.push(`<span class="${k % 5 === 2 ? 'on' : ''}">${m.toLocaleDateString(undefined, { month: 'short', year: 'numeric' })}</span>`);
    }
    months.innerHTML = items.join('') + items.join('');
  }

  /* ---------- Pricing ---------- */
  const plansEl = $('#plans'), seg = $('#region');
  if (plansEl && seg) {
    const prices = {
      in: { m: '₹99', y: '₹499', l: '₹999', ym: 'About ₹42 a month. Save 58%.', offer: 'Launch offer: ₹299 for your first year' },
      us: { m: '$4.99', y: '$19.99', l: '$39.99', ym: 'About $1.67 a month. Save 67%.', offer: '7-day free trial' },
    };
    const proList = ['Everything in Free', 'Unlimited smart picks', 'Unlimited video compression', 'Unlimited Live Photo to still'];
    const li = t => `<li>${icon('check')}<span>${t}</span></li>`;
    const render = r => {
      const p = prices[r];
      plansEl.innerHTML = [
        { name: 'Free', price: r === 'in' ? '₹0' : '$0', per: '', sub: 'Free forever. No trial clock.', list: ['Full scan and storage view', 'Swipe deck and Time Machine', 'Delete by hand, no limits', '20 smart picks a day', '3 video compressions a day', 'Widgets, streaks and Wrapped'] },
        { name: 'Monthly', price: p.m, per: 'a month', sub: 'Cancel anytime.', list: proList },
        { name: 'Yearly', tag: 'Best value', hero: true, price: p.y, per: 'a year', sub: p.ym, offer: p.offer, list: [...proList, 'Family Sharing for up to 5'] },
        { name: 'Lifetime', price: p.l, per: 'once', sub: 'Pay once. Yours to keep.', list: [...proList, 'Family Sharing for up to 5'] },
      ].map((c, k) => `<article class="card plan ${c.hero ? 'hero-plan' : ''} in" style="--i:${k}">
          <div class="name"><span>${c.name}</span>${c.tag ? `<span class="tag">${c.tag}</span>` : ''}</div>
          <div class="price price-swap">${c.price}${c.per ? ` <small>${c.per}</small>` : ''}</div>
          <p class="sub">${c.sub}</p>
          ${c.offer ? `<div class="offer">${c.offer}</div>` : ''}
          <ul>${c.list.map(li).join('')}</ul>
        </article>`).join('');
    };
    const pick = (r, animate) => {
      seg.dataset.i = r === 'us' ? 1 : 0;
      $$('button', seg).forEach(b => b.setAttribute('aria-pressed', String(b.dataset.r === r)));
      if (!animate || still()) { render(r); return }
      $$('.price-swap', plansEl).forEach(x => x.classList.add('out'));
      setTimeout(() => {
        render(r);
        $$('.price-swap', plansEl).forEach(x => x.classList.add('out'));
        requestAnimationFrame(() => requestAnimationFrame(() => $$('.price-swap', plansEl).forEach(x => x.classList.remove('out'))));
      }, 180);
    };
    seg.addEventListener('click', e => { const b = e.target.closest('button'); if (b) pick(b.dataset.r, true) });
    let region = 'us';
    try {
      const tz = Intl.DateTimeFormat().resolvedOptions().timeZone || '';
      if (tz === 'Asia/Kolkata' || tz === 'Asia/Calcutta' || /-IN$/i.test(navigator.language)) region = 'in';
    } catch { /* keep the default */ }
    pick(region, false);
  }
}
