/* ==========================================================================
   mock-data.js · 原型演示数据（全部为本地静态 Mock）
   ========================================================================== */
(function (global) {
  const note = (id, step, oct, dur, extra) => Object.assign({ id, step, oct, dur }, extra || {});
  const rest = (id, dur) => ({ id, rest: true, dur });

  /* ---- 主演示曲目：G 大调小步舞曲（简化示意，用于界面演示） ---- */
  const minuet = {
    id: 'pc_1001',
    title: 'Minuet in G Major',
    titleZh: 'G 大调小步舞曲',
    composer: 'C. Petzold（旧传 J. S. Bach）',
    catalog: 'BWV Anh. 114',
    key: 'G',
    time: [3, 4],
    tempo: 96,
    tempoText: 'Andante',
    measures: [
      {
        n: 1, beats: 1,
        treble: [note('t1', 'D', 5, 1)],
        bass: [note('b1', 'G', 3, 1)]
      },
      {
        n: 2,
        treble: [note('t2', 'G', 4, 0.5), note('t3', 'A', 4, 0.5), note('t4', 'B', 4, 0.5),
          note('t5', 'C', 5, 0.5), note('t6', 'D', 5, 0.5), note('t7', 'G', 4, 0.5)],
        bass: [note('b2', 'G', 2, 1), note('b3', 'D', 3, 1), note('b4', 'B', 3, 1)]
      },
      {
        n: 3, lowConfidence: true,
        treble: [note('t8', 'A', 4, 1), note('t9', 'B', 4, 1, { confidence: 0.58 }), note('t10', 'C', 5, 1)],
        bass: [note('b5', 'D', 3, 1), note('b6', 'F', 3, 1, { alter: 1 }), note('b7', 'A', 3, 1)]
      },
      {
        n: 4,
        treble: [note('t11', 'D', 5, 1), note('t12', 'G', 5, 1), note('t13', 'F', 5, 1, { alter: 1, confidence: 0.72 })],
        bass: [note('b8', 'G', 2, 1), note('b9', 'D', 3, 1), note('b10', 'B', 3, 1)]
      },
      {
        n: 5, lowConfidence: true,
        treble: [note('t14', 'E', 5, 0.5), note('t15', 'D', 5, 0.5), note('t16', 'C', 5, 0.5),
          note('t17', 'B', 4, 0.5), note('t18', 'A', 4, 0.5, { confidence: 0.66 }), note('t19', 'G', 4, 0.5)],
        bass: [note('b11', 'C', 3, 1), note('b12', 'G', 3, 1), note('b13', 'E', 3, 1)]
      },
      {
        n: 6,
        treble: [note('t20', 'F', 4, 1, { alter: 1 }), note('t21', 'G', 4, 1), note('t22', 'A', 4, 1)],
        bass: [note('b14', 'D', 3, 1), note('b15', 'A', 3, 1), note('b16', 'F', 3, 1, { alter: 1 })]
      },
      {
        n: 7, lowConfidence: true,
        treble: [note('t23', 'B', 4, 1), note('t24', 'A', 4, 1), note('t25', 'G', 4, 1)],
        bass: [note('b17', 'G', 2, 1), note('b18', 'D', 3, 1, { confidence: 0.7 }), note('b19', 'B', 3, 1)]
      },
      {
        n: 8,
        treble: [note('t26', 'G', 4, 3, { dotted: true })],
        bass: [note('b20', 'G', 2, 3, { dotted: true })]
      }
    ]
  };

  /* ---- 乐谱版本 ---- */
  const versions = [
    {
      id: 'v4', n: 4, type: '用户确认版本', label: '当前使用', current: true,
      at: '2026-12-17 21:40', source: '用户修订', model: 'omr-piano v0.9.3',
      confidence: 0.94, notes: 47, changes: '修正第 3、5、7 小节临时记号与左手低音'
    },
    {
      id: 'v3', n: 3, type: '用户修订版本', at: '2026-12-17 21:12', source: '用户修订',
      model: 'omr-piano v0.9.3', confidence: 0.89, notes: 47, changes: '修正 6 处音高、2 处时值'
    },
    {
      id: 'v2', n: 2, type: 'AI 初始识别版本', at: '2026-12-17 20:58', source: 'AI 识别',
      model: 'omr-piano v0.9.3', confidence: 0.81, notes: 47, changes: '首次识别输出 MusicXML'
    },
    {
      id: 'v1', n: 1, type: '原始上传资源', at: '2026-12-17 20:55', source: '图片上传',
      model: '—', confidence: null, notes: null, changes: '2 页手机拍摄照片（3000×4000）'
    }
  ];

  /* ---- 曲目列表 ---- */
  const pieces = [
    {
      id: 'pc_1001', title: 'Minuet in G Major', titleZh: 'G 大调小步舞曲',
      composer: 'C. Petzold', status: 'confirmed', statusText: '已确认',
      instrument: '钢琴', difficulty: '初级', fav: true,
      score: null, lastOpen: '今天 09:12', lastPractice: '2 天前', practiceCount: 12,
      learning: '学习中', tags: ['巴洛克', '入门'], pages: 1, measures: 8
    },
    {
      id: 'pc_1002', title: 'Für Elise', titleZh: '致爱丽丝',
      composer: 'L. van Beethoven', status: 'to_verify', statusText: '待校验',
      instrument: '钢琴', difficulty: '中级', fav: true,
      lastOpen: '昨天 22:03', lastPractice: '—', practiceCount: 0,
      learning: '未开始', tags: ['古典', '常见'], pages: 3, measures: 24
    },
    {
      id: 'pc_1003', title: 'Twinkle Variations', titleZh: '小星星变奏曲',
      composer: 'W. A. Mozart', status: 'running', statusText: '识别中 62%',
      instrument: '钢琴', difficulty: '中级', fav: false,
      lastOpen: '今天 08:40', lastPractice: '—', practiceCount: 0,
      learning: '未开始', tags: ['变奏'], pages: 5, measures: 0
    },
    {
      id: 'pc_1004', title: 'Mariage d\'Amour', titleZh: '梦中的婚礼',
      composer: 'P. de Senneville', status: 'failed', statusText: '识别失败',
      instrument: '钢琴', difficulty: '中级', fav: false,
      lastOpen: '12 月 16 日', lastPractice: '—', practiceCount: 0,
      learning: '未开始', tags: ['流行'], pages: 4, measures: 0
    },
    {
      id: 'pc_1005', title: 'Canon in D', titleZh: 'D 大调卡农',
      composer: 'J. Pachelbel', status: 'confirmed', statusText: '已确认',
      instrument: '钢琴', difficulty: '中级', fav: false,
      lastOpen: '12 月 14 日', lastPractice: '12 月 14 日', practiceCount: 5,
      learning: '练习巩固', tags: ['巴洛克'], pages: 4, measures: 32
    },
    {
      id: 'pc_1006', title: 'Happy Birthday', titleZh: '生日快乐',
      composer: 'Traditional', status: 'confirmed', statusText: '已确认',
      instrument: '钢琴', difficulty: '入门', fav: false,
      lastOpen: '12 月 11 日', lastPractice: '12 月 11 日', practiceCount: 3,
      learning: '已掌握', tags: ['入门'], pages: 1, measures: 8
    }
  ];

  /* ---- 识别任务 ---- */
  const tasks = [
    {
      id: 'task_201', piece: 'Twinkle Variations', zh: '小星星变奏曲', kind: 'PDF 识谱',
      status: 'running', progress: 62, pages: 5, donePages: 3,
      started: '今天 08:40', eta: '约 1 分钟', model: 'omr-piano v0.9.3',
      note: '已完成第 1–3 页，可先进入校验'
    },
    {
      id: 'task_202', piece: 'Mariage d\'Amour', zh: '梦中的婚礼', kind: '图片识谱',
      status: 'failed', progress: 0, pages: 4, donePages: 0,
      started: '12 月 16 日 19:22', eta: '—', model: 'omr-piano v0.9.3',
      error: '第 2 页图像质量过低（模糊 / 倾斜 12°），谱线检测失败',
      errorCode: 'IMAGE_QUALITY_LOW'
    },
    {
      id: 'task_203', piece: 'Für Elise', zh: '致爱丽丝', kind: 'PDF 识谱',
      status: 'queued', progress: 0, pages: 3, donePages: 0,
      started: '排队中', eta: '预计 2 分钟', model: 'omr-piano v0.9.3'
    }
  ];

  /* ---- 概览与最近记录 ---- */
  const overview = {
    pieces: 6,
    confirmed: 3,
    toVerify: 2,
    playbackMinutes: 48,
    pendingTasks: 2,
    lastVerify: '今天 09:12'
  };

  const recentOpens = [
    { pieceId: 'pc_1001', title: 'Minuet in G Major', zh: 'G 大调小步舞曲', at: '今天 09:12', action: '自动演奏 · 第 3 小节循环' },
    { pieceId: 'pc_1002', title: 'Für Elise', zh: '致爱丽丝', at: '昨天 22:03', action: '待校验 · 第 1–3 页' },
    { pieceId: 'pc_1003', title: 'Twinkle Variations', zh: '小星星变奏曲', at: '今天 08:40', action: '识别任务进行中' }
  ];

  global.AMC = { score: minuet, versions, pieces, tasks, overview, recentOpens, note };
})(window);
