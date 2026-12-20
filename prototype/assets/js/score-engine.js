/* ==========================================================================
   score-engine.js · 极简五线谱排版与播放引擎（原型用）
   使用 Bravura (SMuFL) 字形 + SVG 几何绘制，度量取自真实字体墨迹包围盒
   ========================================================================== */
(function (global) {
  const S = 10;                       // 谱距（viewBox 单位）
  const T = {                         // SMuFL engravingDefaults 风格线宽
    staff: 1.3, stem: 1.2, beam: 5, ledger: 1.5, thinBar: 1.6, thickBar: 5
  };
  const W = 1000;                     // viewBox 宽度
  const PAD_TOP = 46, PAD_BOTTOM = 44, STAFF_GAP = 34;
  const STAFF_H = 4 * S;
  const SYS_H = PAD_TOP + STAFF_H + STAFF_GAP + STAFF_H + PAD_BOTTOM;
  const STEPS = { C: 0, D: 1, E: 2, F: 3, G: 4, A: 5, B: 6 };
  const GLYPH = {
    gClef: '\uE050', fClef: '\uE062', brace: '\uE000',
    headBlack: '\uE0A4', headHalf: '\uE0A3',
    flat: '\uE260', natural: '\uE261', sharp: '\uE262',
    restWhole: '\uE4E2', restHalf: '\uE4E3', restQuarter: '\uE4E5', restEighth: '\uE4E6',
    dot: '\uE1E7'
  };
  const KEY_SHARPS = { G: 1, D: 2, A: 3, E: 4, C: 0, F: 0 };
  const SHARP_ORDER = [['F', 5], ['C', 5], ['G', 5], ['D', 5]];

  const idx = (step, oct) => oct * 7 + STEPS[step];

  function esc(v) { return String(v); }

  /* ---------------- 单个音符绘制 ---------------- */
  function glyph(x, y, ch, size, cls, extra) {
    return `<text x="${x.toFixed(2)}" y="${y.toFixed(2)}" font-size="${size.toFixed(1)}" ` +
      `text-anchor="middle" class="${cls || 'glyph'}"${extra || ''}>${ch}</text>`;
  }

  function accGlyph(alter) {
    return alter === -1 ? GLYPH.flat : alter === 1 ? GLYPH.sharp : GLYPH.natural;
  }

  /* ---------------- 单行谱表 ---------------- */
  /**
   * @param {Array} notes 该谱表的音符
   * @param {Object} g 几何信息
   */
  function renderStaffNotes(notes, g, opts) {
    const { staffTop, bottomIdx, mx, mw, beats, staff } = g;
    const staffBottom = staffTop + STAFF_H;
    const padL = 14, padR = 20;
    const innerW = Math.max(10, mw - padL - padR);
    const yOf = (n) => staffBottom - ((idx(n.step, n.oct) - bottomIdx) * S) / 2;

    let out = '';
    let onset = 0;
    // 计算位置与符干方向
    const laid = [];
    notes.forEach((n, i) => {
      const x = mx + padL + (onset / beats) * innerW;
      const dur = n.dur || 1;
      if (n.rest) {
        laid.push({ n, x, y: staffTop + 2 * S, dur, i, rest: true });
      } else {
        const y = yOf(n);
        const rel = idx(n.step, n.oct) - bottomIdx;
        laid.push({ n, x, y, dur, i, rest: false, rel, stemUp: rel < 4 });
      }
      onset += dur;
    });

    // 符杠分组（连续八分及更短）
    const beamed = new Set();
    let group = [];
    const flush = () => {
      if (group.length >= 2) {
        const up = group.filter((o) => o.stemUp).length * 2 >= group.length;
        const off = 0.55 * S * (up ? 1 : -1);
        const xs = group.map((o) => o.x + off);
        const beamTop = (o) => up ? o.y - 3.2 * S : o.y + 3.2 * S;
        let y0 = beamTop(group[0]);
        let y1 = beamTop(group[group.length - 1]);
        const maxSlope = 1.1 * S;
        y1 = Math.max(y0 - maxSlope, Math.min(y0 + maxSlope, y1));
        const x0 = xs[0], x1 = xs[xs.length - 1] + 0.4 * S;
        const th = T.beam;
        if (up) {
          out += `<polygon class="beam" points="${x0.toFixed(2)},${y0.toFixed(2)} ${x1.toFixed(2)},${y1.toFixed(2)} ${x1.toFixed(2)},${(y1 + th).toFixed(2)} ${x0.toFixed(2)},${(y0 + th).toFixed(2)}"/>`;
        } else {
          out += `<polygon class="beam" points="${x0.toFixed(2)},${(y0 - th).toFixed(2)} ${x1.toFixed(2)},${(y1 - th).toFixed(2)} ${x1.toFixed(2)},${y1.toFixed(2)} ${x0.toFixed(2)},${y0.toFixed(2)}"/>`;
        }
        group.forEach((o, k) => {
          const sx = xs[k];
          const by = y0 + (y1 - y0) * ((sx - x0) / Math.max(1, x1 - x0));
          const sy = up ? o.y + 0.1 * S : o.y - 0.1 * S;
          out += `<line class="stem" x1="${sx.toFixed(2)}" y1="${sy.toFixed(2)}" x2="${sx.toFixed(2)}" y2="${by.toFixed(2)}"/>`;
          beamed.add(o.i);
        });
      }
      group = [];
    };
    laid.forEach((o) => {
      const short = !o.rest && o.dur <= 0.5;
      if (!short) { flush(); return; }
      if (group.length) group.push(o);
      else group = [o];
    });
    flush();

    // 绘制音符
    laid.forEach((o) => {
      const nid = o.n.id;
      const lowConf = (o.n.confidence !== undefined && o.n.confidence < 0.75);
      out += `<g class="note" data-n="${esc(nid)}" data-m="${g.mn}">`;

      if (o.rest) {
        const gch = o.dur >= 2 ? GLYPH.restHalf : o.dur <= 0.5 ? GLYPH.restEighth : GLYPH.restQuarter;
        const ry = o.dur >= 2 ? staffTop + 2 * S : o.dur <= 0.5 ? staffTop + 1.9 * S : staffTop + 2 * S;
        out += glyph(o.x, ry, gch, 4 * S, 'glyph');
      } else {
        const head = (o.dur >= 2) ? GLYPH.headHalf : GLYPH.headBlack;
        // 加线
        const rel = o.rel;
        if (rel > 8) for (let r = 10; r <= rel; r += 2) out += `<line class="ledger" x1="${(o.x - 0.9 * S).toFixed(2)}" x2="${(o.x + 0.9 * S).toFixed(2)}" y1="${(staffBottom - (r * S) / 2).toFixed(2)}" y2="${(staffBottom - (r * S) / 2).toFixed(2)}"/>`;
        if (rel <= -2) for (let r = -2; r >= rel; r -= 2) out += `<line class="ledger" x1="${(o.x - 0.9 * S).toFixed(2)}" x2="${(o.x + 0.9 * S).toFixed(2)}" y1="${(staffBottom - (r * S) / 2).toFixed(2)}" y2="${(staffBottom - (r * S) / 2).toFixed(2)}"/>`;
        // 临时记号
        if (o.n.alter) {
          out += glyph(o.x - 1.4 * S, o.y, accGlyph(o.n.alter), 4 * S, 'glyph');
        }
        // 符头
        out += glyph(o.x, o.y, head, 4 * S, 'notehead' + (o.dur >= 2 ? ' hollow' : ''));
        // 符干（未被符杠覆盖时）
        if (!beamed.has(o.i)) {
          if (o.stemUp) {
            const top = o.y - 3.4 * S;
            out += `<line class="stem" x1="${(o.x + 0.55 * S).toFixed(2)}" y1="${(o.y + 0.35 * S).toFixed(2)}" x2="${(o.x + 0.55 * S).toFixed(2)}" y2="${top.toFixed(2)}"/>`;
            if (o.dur <= 0.5) out += `<path class="glyph" d="M${(o.x + 0.55 * S).toFixed(2)},${top.toFixed(2)} c 3.4,3.4 3.6,8 1.7,11 c 1.3,-3.6 0.2,-7 -1.7,-8.9 z"/>`;
          } else {
            const bot = o.y + 3.4 * S;
            out += `<line class="stem" x1="${(o.x - 0.55 * S).toFixed(2)}" y1="${(o.y - 0.35 * S).toFixed(2)}" x2="${(o.x - 0.55 * S).toFixed(2)}" y2="${bot.toFixed(2)}"/>`;
            if (o.dur <= 0.5) out += `<path class="glyph" d="M${(o.x - 0.55 * S).toFixed(2)},${bot.toFixed(2)} c 3.4,-3.4 3.6,-8 1.7,-11 c 1.3,3.6 0.2,7 -1.7,8.9 z"/>`;
          }
        }
        // 附点
        if (o.n.dotted) out += glyph(o.x + 1.0 * S, o.y - (o.rel % 2 === 0 ? 0.5 * S : 0), GLYPH.dot, 4 * S, 'glyph');
        // 低置信度标记
        if (lowConf) {
          out += `<circle class="conf-flag" cx="${(o.x).toFixed(2)}" cy="${(o.y - 1.9 * S).toFixed(2)}" r="1.5"/>`;
        }
      }
      out += `<rect class="note-select-ring" x="${(o.x - 0.95 * S).toFixed(2)}" y="${(o.y - 0.95 * S).toFixed(2)}" width="${1.9 * S}" height="${1.9 * S}" rx="3"/></g>`;
    });
    return out;
  }

  /* ---------------- 渲染主函数 ---------------- */
  function render(host, model, opts) {
    opts = opts || {};
    const perSystem = opts.perSystem || 4;
    const measures = model.measures;
    const systems = [];
    for (let i = 0; i < measures.length; i += perSystem) systems.push(measures.slice(i, i + perSystem));

    const H = systems.length * SYS_H + 16;
    const x0 = opts.x0 || 18;
    const x1 = W - 18;
    const sharps = KEY_SHARPS[model.key || 'C'] || 0;

    let body = '';
    const layout = [];   // 每个小节的几何 {n, x, w, system}
    const notes = [];    // 播放事件
    let beatCursor = 0;

    systems.forEach((ms, si) => {
      const sysTop = 16 + si * SYS_H;
      const trebleTop = sysTop + PAD_TOP;
      const bassTop = trebleTop + STAFF_H + STAFF_GAP;

      const isFirst = si === 0;
      const clefX = x0 + 2.6 * S;
      const keyX = clefX + 1.4 * S;
      const keyW = sharps * 1.15 * S;
      const timeX = keyX + keyW + 0.5 * S;
      const contentX = timeX + (isFirst ? 1.6 * S : 0) + 0.7 * S;

      // 谱表线
      [trebleTop, bassTop].forEach((top) => {
        for (let l = 0; l < 5; l++) {
          body += `<line class="staff-line" x1="${x0}" y1="${top + l * S}" x2="${x1}" y2="${top + l * S}" stroke-width="${T.staff}"/>`;
        }
      });
      // 左竖线 + 大括号
      body += `<line class="bar-line" x1="${x0}" y1="${trebleTop}" x2="${x0}" y2="${bassTop + STAFF_H}"/>`;
      body += glyph(x0 + 0.55 * S, bassTop + STAFF_H, GLYPH.brace, 4 * (bassTop + STAFF_H - trebleTop) / 4, 'glyph');
      // 谱号
      body += glyph(clefX, trebleTop + 2 * S + 0.906 * S, GLYPH.gClef, 4 * S, 'glyph');
      body += glyph(clefX, bassTop + 1.0 * S, GLYPH.fClef, 4 * S, 'glyph');
      // 调号
      if (sharps) {
        const trebleBottom = trebleTop + STAFF_H;
        const bassBottom = bassTop + STAFF_H;
        for (let k = 0; k < sharps; k++) {
          const [st, oc] = SHARP_ORDER[k];
          body += glyph(keyX + 0.2 * S + k * 1.15 * S, trebleBottom - ((idx(st, oc) - 30) * S) / 2, GLYPH.sharp, 4 * S, 'glyph');
          const bo = oc - 2;
          body += glyph(keyX + 0.2 * S + k * 1.15 * S, bassBottom - ((idx(st, bo) - 18) * S) / 2, GLYPH.sharp, 4 * S, 'glyph');
        }
      }
      // 拍号
      if (isFirst && model.time) {
        const [num, den] = model.time;
        const dg = (d) => String.fromCodePoint(0xE080 + d);
        body += glyph(timeX + 0.75 * S, trebleTop + S, dg(num), 4 * S, 'glyph');
        body += glyph(timeX + 0.75 * S, trebleTop + 3 * S, dg(den), 4 * S, 'glyph');
        body += glyph(timeX + 0.75 * S, bassTop + S, dg(num), 4 * S, 'glyph');
        body += glyph(timeX + 0.75 * S, bassTop + 3 * S, dg(den), 4 * S, 'glyph');
      }

      // 小节宽度按拍数加权（弱起小节更窄）
      const usable = x1 - contentX;
      const wts = ms.map((m) => Math.pow(m.beats || (model.time ? model.time[0] : 4), 0.72));
      const wsum = wts.reduce((a, b) => a + b, 0);
      const widths = wts.map((w) => Math.max(52, (usable * w) / wsum));
      const wReal = widths.reduce((a, b) => a + b, 0);
      const k = wReal > usable ? usable / wReal : 1;

      ms.forEach((m, mi) => {
        const mw = widths[mi] * k;
        const mx = contentX + widths.slice(0, mi).reduce((a, b) => a + b, 0) * k;
        const beats = m.beats || (model.time ? model.time[0] * 4 / model.time[1] : 4);
        const isLast = si === systems.length - 1 && mi === ms.length - 1;

        // 小节底色 / 命中区
        if (!opts.paper) {
          body += `<rect class="measure-warn-band" x="${mx.toFixed(2)}" y="${trebleTop - 14}" width="${mw.toFixed(2)}" height="${(bassTop + STAFF_H - trebleTop + 28).toFixed(2)}" opacity="${m.lowConfidence ? 0.9 : 0}" pointer-events="none"/>`;
          body += `<rect class="measure-band" data-band="${m.n}" x="${mx.toFixed(2)}" y="${trebleTop - 14}" width="${mw.toFixed(2)}" height="${(bassTop + STAFF_H - trebleTop + 28).toFixed(2)}" pointer-events="none"/>`;
          body += `<rect class="measure-region" data-m="${m.n}" x="${mx.toFixed(2)}" y="${trebleTop - 16}" width="${mw.toFixed(2)}" height="${(bassTop + STAFF_H - trebleTop + 32).toFixed(2)}"/>`;
        }

        // 小节内的音符（控制最高音用于调号提示）
        const geo = { staffTop: trebleTop, bottomIdx: 30, mx, mw, beats, mn: m.n, staff: 'treble' };
        body += renderStaffNotes(m.treble || [], geo, opts);
        body += renderStaffNotes(m.bass || [], Object.assign({}, geo, { staffTop: bassTop, bottomIdx: 18, staff: 'bass' }), opts);

        // 小节线
        const bx = mx + mw;
        const thick = isLast;
        body += `<line class="bar-line${thick ? ' thick' : ''}" x1="${bx.toFixed(2)}" y1="${trebleTop}" x2="${bx.toFixed(2)}" y2="${trebleTop + STAFF_H}" stroke-width="${thick ? T.thickBar : T.thinBar}"/>`;
        body += `<line class="bar-line${thick ? ' thick' : ''}" x1="${bx.toFixed(2)}" y1="${bassTop}" x2="${bx.toFixed(2)}" y2="${bassTop + STAFF_H}" stroke-width="${thick ? T.thickBar : T.thinBar}"/>`;

        // 小节号
        body += `<text class="mnum" x="${(mx + 2).toFixed(2)}" y="${(trebleTop - 8).toFixed(2)}">${m.n}</text>`;

        layout.push({ n: m.n, x: mx, w: mw, system: si, trebleTop, bassTop });

        // 收集播放事件
        let o = beatCursor;
        (m.treble || []).forEach((n, i) => {
          if (!n.rest) notes.push({ id: n.id, m: m.n, staff: 'treble', start: o, dur: n.dur || 1, step: n.step, oct: n.oct, i });
          o += n.dur || 1;
        });
        let ob = beatCursor;
        (m.bass || []).forEach((n, i) => {
          if (!n.rest) notes.push({ id: n.id, m: m.n, staff: 'bass', start: ob, dur: n.dur || 1, step: n.step, oct: n.oct, i });
          ob += n.dur || 1;
        });
        beatCursor += beats;
      });

      // 速度术语
      if (isFirst && model.tempoText) {
        body += `<text x="${(x0 + 2)}" y="${(trebleTop - 22)}" font-family="var(--font-serif)" font-size="11" fill="#6b645a" font-style="italic">${model.tempoText}</text>`;
      }
    });

    const svg = `<svg class="score-svg${opts.paper ? ' scan-svg' : ''}" viewBox="0 0 ${W} ${H}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="乐谱">${body}</svg>`;
    if (host) host.innerHTML = svg;

    // 引用表
    const root = host ? host.querySelector('svg') : null;
    const refs = { notes: {}, measures: {}, bands: {} };
    if (root) {
      root.querySelectorAll('.note').forEach((el) => { refs.notes[el.dataset.n] = el; });
      root.querySelectorAll('.measure-region').forEach((el) => { refs.measures[el.dataset.m] = el; });
      root.querySelectorAll('.measure-band').forEach((el) => { refs.bands[el.dataset.band] = el; });
    }
    return { svg, width: W, height: H, layout, notes, refs, beatTotal: beatCursor };
  }

  /* ---------------- 简易音源（Web Audio 合成钢琴音色） ---------------- */
  const Sound = (function () {
    let ctx, master;
    const STEP_SEMI = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
    function ensure() {
      if (!ctx) {
        const AC = window.AudioContext || window.webkitAudioContext;
        if (!AC) return null;
        ctx = new AC();
        master = ctx.createGain();
        master.gain.value = 0.7;
        master.connect(ctx.destination);
      }
      if (ctx.state === 'suspended') ctx.resume();
      return ctx;
    }
    function midi(step, oct, alter) { return 12 * (oct + 1) + STEP_SEMI[step] + (alter || 0); }
    let timbre = 'piano';
    function setTimbre(t) { timbre = t; }
    function setVolume(v) { if (master) master.gain.value = Math.max(0, Math.min(1, v)) * 0.9; }
    function play(step, oct, alter, durSec, gain) {
      const c = ensure();
      if (!c || !step) return;
      const f = 440 * Math.pow(2, (midi(step, oct, alter) - 69) / 12);
      const t = c.currentTime;
      const g = c.createGain();
      g.connect(master);
      const filt = c.createBiquadFilter();
      filt.type = 'lowpass';
      filt.frequency.value = Math.min(7000, f * (timbre === 'harpsichord' ? 11 : 8));
      filt.Q.value = 0.4;
      filt.connect(g);
      const len = Math.max(0.32, Math.min(2.6, (durSec || 0.5) * (timbre === 'harpsichord' ? 1.1 : 1.7)));
      const partials = timbre === 'epiano' ? [[1, 0.5], [2, 0.26], [3, 0.1], [4, 0.05]]
        : timbre === 'harpsichord' ? [[1, 0.55], [2, 0.3], [4, 0.18], [6, 0.08]]
          : [[1, 0.62], [2, 0.16], [3, 0.07]];
      const wave = timbre === 'harpsichord' ? 'sawtooth' : 'sine';
      partials.forEach(([h, a]) => {
        const o = c.createOscillator();
        o.type = wave;
        o.frequency.value = f * h;
        o.detune.value = (Math.random() - 0.5) * 5;
        const og = c.createGain();
        og.gain.value = a;
        o.connect(og); og.connect(filt);
        o.start(t); o.stop(t + len + 0.05);
      });
      g.gain.setValueAtTime(0.0001, t);
      g.gain.exponentialRampToValueAtTime(gain === undefined ? 0.2 : gain, t + 0.008);
      g.gain.exponentialRampToValueAtTime(0.0001, t + len);
    }
    return { play, setVolume, setTimbre };
  })();

  /* ---------------- 播放引擎 ---------------- */
  function Player(host, score, view, opts) {
    opts = opts || {};
    const state = {
      playing: false, t: 0, tempo: score.tempo || 96,
      loopFrom: null, loopTo: null, solo: null, muted: {},
      lastNow: 0, raf: null, lastMeasure: null, sound: opts.sound !== false
    };
    const totalBeats = view.beatTotal;
    const listeners = {};
    let prevT = 0;

    function emit(k, v) { (listeners[k] || []).forEach((f) => f(v)); }
    function dur() { return totalBeats * 60 / state.tempo; }

    function clearHL() {
      Object.values(view.refs.notes).forEach((el) => el.classList.remove('is-playing'));
      Object.values(view.refs.bands).forEach((el) => el.classList.remove('is-on'));
    }

    function paint(trigger) {
      clearHL();
      let cur = null;
      const spb = 60 / state.tempo;
      const tBeat = state.t / spb;
      const prevBeat = prevT / spb;
      view.notes.forEach((n) => {
        if (tBeat >= n.start && tBeat < n.start + n.dur) {
          const el = view.refs.notes[n.id];
          if (el && !(state.solo && state.solo !== n.staff) && !state.muted[n.staff]) {
            el.classList.add('is-playing');
            cur = n.m;
          }
        }
        // 触发音源
        if (trigger && state.sound && n.start > prevBeat - 0.001 && n.start <= tBeat + 0.001) {
          if (!state.muted[n.staff] && (!state.solo || state.solo === n.staff)) {
            Sound.play(n.step, n.oct, n.alter, n.dur * spb);
          }
        }
      });
      if (cur !== null) {
        const band = view.refs.bands[cur];
        if (band) band.classList.add('is-on');
        if (cur !== state.lastMeasure) { state.lastMeasure = cur; emit('measure', cur); }
      }
      prevT = state.t;
      emit('time', { t: state.t, total: dur(), beat: state.t * state.tempo / 60 });
    }

    function tick(now) {
      if (!state.playing) return;
      const dt = (now - state.lastNow) / 1000;
      state.lastNow = now;
      const before = state.t;
      state.t += dt;
      const d = dur();
      if (state.loopFrom !== null && state.t >= state.loopTo) {
        state.t = state.loopFrom;
        prevT = state.t - 0.001;
      } else if (state.t >= d) {
        state.t = d;
        paint();
        stop(true);
        return;
      }
      if (before !== state.t) paint(true);
      state.raf = requestAnimationFrame(tick);
    }

    function play() {
      if (state.playing) return;
      if (state.t >= dur() - 0.01) state.t = 0;
      prevT = state.t - 0.001;
      state.playing = true;
      state.lastNow = performance.now();
      state.raf = requestAnimationFrame(tick);
      emit('state', true);
    }
    function pause() {
      state.playing = false;
      if (state.raf) cancelAnimationFrame(state.raf);
      emit('state', false);
    }
    function stop(ended) {
      state.playing = false;
      if (state.raf) cancelAnimationFrame(state.raf);
      if (!ended) state.t = 0;
      clearHL();
      prevT = state.t;
      state.lastMeasure = null;
      emit('state', false);
      emit('time', { t: state.t, total: dur(), beat: state.t * state.tempo / 60 });
      if (ended) emit('ended', true);
    }
    function seekRatio(r) {
      state.t = Math.max(0, Math.min(1, r)) * dur();
      prevT = state.t;
      paint(false);
    }
    function seekBeat(b) {
      state.t = Math.max(0, Math.min(totalBeats, b)) * 60 / state.tempo;
      prevT = state.t;
      paint(false);
    }
    function seekMeasure(mn) {
      const lay = view.layout.find((l) => l.n === mn);
      if (!lay) return;
      const beat = view.notes.filter((n) => n.m < mn).reduce((a, n) => Math.max(a, n.start + n.dur), 0);
      state.t = Math.min(dur(), beat * 60 / state.tempo);
      prevT = state.t;
      paint(false);
    }
    function setTempo(v) {
      const ratio = state.t / dur();
      state.tempo = v;
      state.t = ratio * dur();
      emit('tempo', v);
    }

    return {
      state, play, pause, stop, seekRatio, seekBeat, seekMeasure, setTempo,
      on(k, f) { (listeners[k] = listeners[k] || []).push(f); },
      totalBeats, dur
    };
  }

  global.Score = { render, Player, Sound, S, W, GLYPH };
})(window);
