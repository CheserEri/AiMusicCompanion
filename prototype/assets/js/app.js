/* ==========================================================================
   app.js · 原型外壳：导航、图标、Toast、Modal、通用交互
   ========================================================================== */
(function (global) {
  const I = {
    home: '<path d="M3 10.5 12 3l9 7.5"/><path d="M5.5 9.5V21h13V9.5"/>',
    library: '<rect x="3" y="4" width="6" height="16" rx="1.5"/><rect x="12" y="4" width="4" height="16" rx="1.5"/><path d="M18.5 5.5 21 20"/>',
    upload: '<path d="M12 16V4"/><path d="m7.5 8.5 4.5-4.5 4.5 4.5"/><path d="M4 15v3.5A1.5 1.5 0 0 0 5.5 20h13a1.5 1.5 0 0 0 1.5-1.5V15"/>',
    practice: '<path d="M4 20V9"/><path d="M9.3 20V4"/><path d="M14.7 20v-8"/><path d="M20 20V7"/>',
    chart: '<path d="M4 19h16"/><path d="M7 16V9"/><path d="M12 16V5"/><path d="M17 16v-4"/>',
    settings: '<circle cx="12" cy="12" r="3.2"/><path d="M12 2.8v2.4M12 18.8v2.4M2.8 12h2.4M18.8 12h2.4M5.5 5.5l1.7 1.7M16.8 16.8l1.7 1.7M18.5 5.5l-1.7 1.7M7.2 16.8l-1.7 1.7"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5"/>',
    bell: '<path d="M18 9a6 6 0 1 0-12 0c0 5-2 6-2 6h16s-2-1-2-6"/><path d="M10.5 19a1.8 1.8 0 0 0 3 0"/>',
    help: '<circle cx="12" cy="12" r="9"/><path d="M9.6 9.2a2.6 2.6 0 0 1 5 1c0 1.7-2.4 2-2.4 3.6"/><circle cx="12" cy="17.4" r=".8" fill="currentColor" stroke="none"/>',
    play: '<path d="M8 5.5v13l11-6.5z" fill="currentColor" stroke="none"/>',
    pause: '<rect x="7" y="5" width="3.6" height="14" rx="1" fill="currentColor" stroke="none"/><rect x="13.4" y="5" width="3.6" height="14" rx="1" fill="currentColor" stroke="none"/>',
    stop: '<rect x="6.5" y="6.5" width="11" height="11" rx="2" fill="currentColor" stroke="none"/>',
    prev: '<path d="M18 5.5v13L9 12z" fill="currentColor" stroke="none"/><rect x="5" y="5.5" width="2.2" height="13" rx="1" fill="currentColor" stroke="none"/>',
    next: '<path d="M6 5.5v13L15 12z" fill="currentColor" stroke="none"/><rect x="16.8" y="5.5" width="2.2" height="13" rx="1" fill="currentColor" stroke="none"/>',
    repeat: '<path d="M17 3.5 20.5 7 17 10.5"/><path d="M20.5 7H8a4 4 0 0 0-4 4v1"/><path d="M7 20.5 3.5 17 7 13.5"/><path d="M3.5 17H16a4 4 0 0 0 4-4v-1"/>',
    loop: '<rect x="4" y="5" width="16" height="14" rx="3"/><path d="M9 12h6"/><path d="m13 10 2 2-2 2"/>',
    zoomIn: '<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5M11 8.4v5.2M8.4 11h5.2"/>',
    zoomOut: '<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5M8.4 11h5.2"/>',
    check: '<path d="m4.5 12.5 5 5 10-11"/>',
    x: '<path d="M6 6l12 12M18 6 6 18"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    trash: '<path d="M4 7h16"/><path d="M9.5 7V4.8h5V7"/><path d="M6.5 7l1 12.2h9L17.5 7"/><path d="M10.5 11v4.5M13.5 11v4.5"/>',
    edit: '<path d="M4 20h4l10-10-4-4L4 16z"/><path d="m14 6 4 4"/>',
    undo: '<path d="M8 8H4V4"/><path d="M4.5 8.5A8 8 0 1 1 5 16"/>',
    redo: '<path d="M16 8h4V4"/><path d="M19.5 8.5A8 8 0 1 0 19 16"/>',
    mic: '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11.5a6.5 6.5 0 0 0 13 0"/><path d="M12 18v3"/>',
    keyboard: '<rect x="2.5" y="6" width="19" height="12" rx="2.5"/><path d="M7 10v4M11 10v4M15 10v4"/>',
    download: '<path d="M12 4v11"/><path d="m7.5 10.5 4.5 4.5 4.5-4.5"/><path d="M4.5 19.5h15"/>',
    filter: '<path d="M3.5 6h17"/><path d="M6.5 12h11"/><path d="M10 18h4"/>',
    grid: '<rect x="3.5" y="3.5" width="7" height="7" rx="1.5"/><rect x="13.5" y="3.5" width="7" height="7" rx="1.5"/><rect x="3.5" y="13.5" width="7" height="7" rx="1.5"/><rect x="13.5" y="13.5" width="7" height="7" rx="1.5"/>',
    list: '<path d="M4 6.5h16M4 12h16M4 17.5h16"/>',
    star: '<path d="m12 3.8 2.6 5.3 5.9.8-4.3 4.1 1 5.8-5.2-2.8-5.2 2.8 1-5.8L3.5 9.9l5.9-.8z"/>',
    music: '<circle cx="7" cy="18" r="2.6"/><circle cx="18" cy="15.6" r="2.6"/><path d="M9.6 18V7.2l11-2v10.4"/>',
    clock: '<circle cx="12" cy="12" r="8.6"/><path d="M12 7.4V12l3.2 2"/>',
    alert: '<path d="M12 4 2.8 20h18.4z"/><path d="M12 10v4.4"/><circle cx="12" cy="17.4" r=".75" fill="currentColor" stroke="none"/>',
    refresh: '<path d="M20 12a8 8 0 1 1-2.6-5.9"/><path d="M20 4.5V11h-6.4"/>',
    eye: '<path d="M2.5 12S6 6.2 12 6.2 21.5 12 21.5 12 18 17.8 12 17.8 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
    save: '<path d="M5 4.5h11l3 3V19a.5.5 0 0 1-.5.5h-13A.5.5 0 0 1 5 19z"/><path d="M8.5 4.5v5h7v-5"/><rect x="8" y="13" width="8" height="6.5" rx="1"/>',
    image: '<rect x="3" y="4.5" width="18" height="15" rx="2.5"/><circle cx="8.6" cy="10" r="1.7"/><path d="m4 17 5-4.6 4 3.4 3-2.6 4 3.8"/>',
    pdf: '<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4"/><path d="M9 13h6M9 16.5h4"/>',
    wave: '<path d="M3 12h2l2-5 3 11 3-14 3 12 2-4h3"/>',
    layers: '<path d="m12 3 9 5-9 5-9-5z"/><path d="m3 13 9 5 9-5"/>',
    target: '<circle cx="12" cy="12" r="8.4"/><circle cx="12" cy="12" r="4.4"/><circle cx="12" cy="12" r="1"/>',
    arrowRight: '<path d="M4 12h15"/><path d="m13.5 6.5 5.5 5.5-5.5 5.5"/>',
    arrowLeft: '<path d="M20 12H5"/><path d="m10.5 6.5-5.5 5.5 5.5 5.5"/>',
    chevronDown: '<path d="m6 9.5 6 6 6-6"/>',
    chevronRight: '<path d="m9.5 6 6 6-6 6"/>',
    lock: '<rect x="4.5" y="10.5" width="15" height="10" rx="2.5"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5"/>',
    file: '<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4"/>',
    sliders: '<path d="M5 4v6M5 14v6M12 4v10M12 18v2M19 4v3M19 11v9"/><circle cx="5" cy="12" r="2"/><circle cx="12" cy="16" r="2"/><circle cx="19" cy="9" r="2"/>',
    speaker: '<path d="M4 9.5h3L12 5v14L7 14.5H4z"/><path d="M16 9a4 4 0 0 1 0 6"/>',
    restore: '<path d="M4 12a8 8 0 1 0 8-8"/><path d="M4 4v6h6"/>'
  };

  function icon(name, size) {
    const p = I[name] || I.music;
    return `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"${size ? ` width="${size}" height="${size}"` : ''}>${p}</svg>`;
  }

  const NAV = [
    {
      label: '学习', items: [
        { id: 'home', href: 'index.html', icon: 'home', text: '首页' },
        { id: 'pieces', href: 'pieces.html', icon: 'library', text: '我的曲目' },
        { id: 'import', href: 'import.html', icon: 'upload', text: '导入与识别' }
      ]
    },
    {
      label: '练习', items: [
        { id: 'practice', href: '#', icon: 'practice', text: '练习中心', tag: 'M2', disabled: true },
        { id: 'profile', href: '#', icon: 'chart', text: '学习档案', tag: 'M3', disabled: true }
      ]
    },
    {
      label: '系统', items: [
        { id: 'settings', href: 'settings.html', icon: 'settings', text: '设置' }
      ]
    }
  ];

  function mountShell(cfg) {
    const active = cfg.page;
    const nav = document.createElement('aside');
    nav.className = 'nav';
    nav.innerHTML = `
      <a class="brand" href="index.html">
        <span class="brand-mark">${icon('music', 18)}</span>
        <span>
          <span class="brand-name">AI Music Companion</span>
          <span class="brand-sub">Piano Study</span>
        </span>
      </a>
      ${NAV.map((sec) => `
        <div class="nav-label">${sec.label}</div>
        ${sec.items.map((it) => `
          <a class="nav-item${it.id === active ? ' is-active' : ''}${it.disabled ? ' is-disabled' : ''}"
             href="${it.href}"${it.disabled ? ' aria-disabled="true" onclick="return false"' : ''}>
            ${icon(it.icon)}<span>${it.text}</span>${it.tag ? `<span class="nav-tag">${it.tag}</span>` : ''}
          </a>`).join('')}
      `).join('')}
      <div class="nav-foot">
        <a class="nav-user" href="settings.html">
          <span class="avatar">C</span>
          <span>
            <span class="nav-user-name">陈可乐</span><br>
            <span class="nav-user-mail">个人学习者 · 钢琴</span>
          </span>
        </a>
      </div>`;

    const main = document.querySelector('.main');
    document.querySelector('.shell').prepend(nav);

    const topbar = document.createElement('header');
    topbar.className = 'topbar';
    topbar.innerHTML = `
      <div class="crumb">
        ${cfg.crumb ? cfg.crumb.map((c, i) => `${i ? '<span class="sep">/</span>' : ''}${c.href ? `<a href="${c.href}">${c.text}</a>` : `<b>${c.text}</b>`}`).join('') : `<b>${cfg.title || ''}</b>`}
      </div>
      <div class="topbar-actions">
        <label class="search">${icon('search')}<input placeholder="搜索曲目、版本、任务"><kbd>⌘K</kbd></label>
        <button class="icon-btn" title="通知">${icon('bell')}</button>
        <button class="icon-btn" title="帮助">${icon('help')}</button>
        <span class="avatar" style="width:32px;height:32px;background:#efe6d6;color:#6b5b42;border-color:#dfd2bb">C</span>
      </div>`;
    main.prepend(topbar);
    document.body.classList.add('is-ready');
  }

  /* ---------------- Toast ---------------- */
  function toast(msg, type) {
    let wrap = document.querySelector('.toasts');
    if (!wrap) {
      wrap = document.createElement('div');
      wrap.className = 'toasts';
      document.body.appendChild(wrap);
    }
    const el = document.createElement('div');
    el.className = 'toast';
    const ico = type === 'error' ? 'alert' : type === 'warn' ? 'alert' : 'check';
    el.innerHTML = `${icon(ico)}<span>${msg}</span>`;
    wrap.appendChild(el);
    setTimeout(() => {
      el.classList.add('is-out');
      setTimeout(() => el.remove(), 260);
    }, 2600);
  }

  /* ---------------- Modal ---------------- */
  function confirm(cfg) {
    const scrim = document.createElement('div');
    scrim.className = 'scrim';
    scrim.innerHTML = `
      <div class="modal" role="dialog" aria-modal="true">
        <div class="modal-hd">
          <h3>${cfg.title}</h3>
          ${cfg.desc ? `<p>${cfg.desc}</p>` : ''}
        </div>
        ${cfg.body ? `<div class="modal-bd">${cfg.body}</div>` : ''}
        <div class="modal-ft">
          <button class="btn btn-outline" data-no>${cfg.cancelText || '取消'}</button>
          <button class="btn ${cfg.danger ? 'btn-danger' : 'btn-primary'}" data-yes>${cfg.okText || '确认'}</button>
        </div>
      </div>`;
    document.body.appendChild(scrim);
    requestAnimationFrame(() => scrim.classList.add('is-open'));
    const close = () => {
      scrim.classList.remove('is-open');
      setTimeout(() => scrim.remove(), 220);
    };
    scrim.querySelector('[data-no]').onclick = close;
    scrim.querySelector('[data-yes]').onclick = () => { close(); cfg.onOk && cfg.onOk(); };
    scrim.onclick = (e) => { if (e.target === scrim) close(); };
    return { close };
  }

  function openModal(html) {
    const scrim = document.createElement('div');
    scrim.className = 'scrim';
    scrim.innerHTML = `<div class="modal">${html}</div>`;
    document.body.appendChild(scrim);
    requestAnimationFrame(() => scrim.classList.add('is-open'));
    scrim.addEventListener('click', (e) => {
      if (e.target === scrim || e.target.closest('[data-close]')) {
        scrim.classList.remove('is-open');
        setTimeout(() => scrim.remove(), 220);
      }
    });
    return scrim;
  }

  const fmt = {
    bpm: (v) => `${v} BPM`,
    mmss: (s) => `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(Math.floor(s % 60)).padStart(2, '0')}`
  };

  /* 装饰性谱表缩略图（用于曲目列表卡片） */
  function staffThumb(seed) {
    let s = (seed || 1) * 9301 + 49297;
    const rnd = () => { s = (s * 9301 + 49297) % 233280; return s / 233280; };
    const space = 7, w = 320, left = 52;
    let g = '';
    [10, 60].forEach((top) => {
      for (let l = 0; l < 5; l++) {
        g += `<line x1="0" y1="${top + l * space}" x2="${w}" y2="${top + l * space}" stroke="#4a4238" stroke-width=".7"/>`;
      }
      // 谱号
      g += `<text x="26" y="${top + 2 * space + 2}" font-size="${space * 4}" font-family="Bravura" fill="#4a4238">${top === 10 ? '\uE050' : '\uE062'}</text>`;
      let x = left;
      while (x < w - 10) {
        const y = top + space * (0.5 + Math.floor(rnd() * 8) * 0.5);
        g += `<ellipse cx="${x}" cy="${y}" rx="${space * 0.6}" ry="${space * 0.5}" fill="#4a4238" transform="rotate(-20 ${x} ${y})"/>`;
        g += `<line x1="${x + space * 0.55}" y1="${y}" x2="${x + space * 0.55}" y2="${y - space * 3.2}" stroke="#4a4238" stroke-width=".9"/>`;
        x += space * (1.2 + rnd() * 2.2);
      }
    });
    return `<svg viewBox="0 0 ${w} 100" preserveAspectRatio="xMidYMid slice">${g}</svg>`;
  }

  global.AMCApp = { icon, mountShell, toast, confirm, openModal, fmt, staffThumb };
})(window);
