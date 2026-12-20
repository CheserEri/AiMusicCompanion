-- ============================================================================
-- dev_seed.sql · 开发演示数据
-- 与 prototype 原型的《G 大调小步舞曲》演示数据保持一致，仅用于开发环境。
-- 执行：./db/migrate.sh seed
-- 注意：可重复执行（ON CONFLICT DO NOTHING）；不要在生产环境执行。
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 用户与设置
-- ----------------------------------------------------------------------------
INSERT INTO users (id, email, username, password_hash, status, created_at, updated_at)
VALUES (1, 'chen@example.com', '陈可乐',
        '$argon2id$v=19$m=65536,t=3,p=4$demo$not-a-real-hash-dev-only',
        'active', '2026-12-11T10:00:00+08:00', '2026-12-11T10:00:00+08:00')
ON CONFLICT DO NOTHING;

INSERT INTO user_settings (id, user_id, default_instrument, default_practice_mode, default_tempo,
                           audio_save_preference, notification_prefs, privacy_prefs)
VALUES (1, 1, 'piano', 'follow', 90, 'ask', '{}'::jsonb, '{"training_opt_in": false}'::jsonb)
ON CONFLICT DO NOTHING;

INSERT INTO consent_records (id, user_id, consent_type, consent_version, granted, granted_at, revoked_at, created_at)
VALUES
  (1, 1, 'processing', '2026-11', true,  '2026-12-11T10:00:00+08:00', NULL, '2026-12-11T10:00:00+08:00'),
  (2, 1, 'analytics',  '2026-11', true,  '2026-12-11T10:00:00+08:00', NULL, '2026-12-11T10:00:00+08:00'),
  (3, 1, 'training',   '2026-11', false, NULL,                        '2026-12-11T10:00:00+08:00', '2026-12-11T10:00:00+08:00')
ON CONFLICT DO NOTHING;

INSERT INTO learning_profiles (id, user_id, total_practice_seconds, total_practice_count,
                               total_piece_count, mastered_piece_count, current_streak, updated_at)
VALUES (1, 1, 2880, 6, 3, 1, 2, '2026-12-19T09:12:00+08:00')
ON CONFLICT DO NOTHING;

-- ----------------------------------------------------------------------------
-- 曲目与版本
-- ----------------------------------------------------------------------------
INSERT INTO scores (id, user_id, title, composer, instrument, difficulty, learning_status, status,
                    description, created_at, updated_at)
VALUES (1001, 1, 'Minuet in G Major', 'C. Petzold（旧传 J. S. Bach）', 'piano', 'beginner',
        'learning', 'confirmed', 'G 大调小步舞曲 · BWV Anh. 114',
        '2026-12-17T20:55:00+08:00', '2026-12-17T21:40:00+08:00')
ON CONFLICT DO NOTHING;

INSERT INTO score_tags (id, score_id, tag, created_at)
VALUES
  (1, 1001, '巴洛克', '2026-12-17T20:56:00+08:00'),
  (2, 1001, '入门',   '2026-12-17T20:56:00+08:00')
ON CONFLICT DO NOTHING;

-- 版本：v1 原始上传 → v2 AI 初始识别 → v3 用户修订 → v4 用户确认（当前使用）
INSERT INTO score_versions (id, score_id, version_number, version_type, source_type,
                            musicxml_object_key, midi_object_key, recognition_model, model_version,
                            recognition_confidence, change_summary, created_at)
VALUES
  (41, 1001, 1, 'original', 'image', NULL, NULL, NULL, NULL, NULL,
   '2 页手机拍摄照片（3000×4000）', '2026-12-17T20:55:00+08:00'),
  (42, 1001, 2, 'ai_initial', 'image',
   'scores/1001/versions/42/score.musicxml', 'scores/1001/versions/42/score.mid',
   'omr-piano', '0.9.3', 0.810, '首次识别输出 MusicXML', '2026-12-17T20:58:00+08:00'),
  (43, 1001, 3, 'user_revision', 'image',
   'scores/1001/versions/43/score.musicxml', 'scores/1001/versions/43/score.mid',
   'omr-piano', '0.9.3', 0.890, '修正 6 处音高、2 处时值', '2026-12-17T21:12:00+08:00'),
  (44, 1001, 4, 'user_confirmed', 'image',
   'scores/1001/versions/44/score.musicxml', 'scores/1001/versions/44/score.mid',
   'omr-piano', '0.9.3', 0.940, '修正第 3、5、7 小节临时记号与左手低音', '2026-12-17T21:40:00+08:00')
ON CONFLICT DO NOTHING;

INSERT INTO score_pages (id, score_version_id, page_number, original_image_object_key,
                         rendered_image_object_key, page_metadata, created_at)
VALUES
  (101, 41, 1, 'scores/1001/original/p1.jpg', NULL,
   '{"width":3000,"height":4000,"dpi":300,"skew_corrected_deg":-0.4}'::jsonb, '2026-12-17T20:55:00+08:00'),
  (102, 41, 2, 'scores/1001/original/p2.jpg', NULL,
   '{"width":3000,"height":4000,"dpi":300,"skew_corrected_deg":0.2}'::jsonb, '2026-12-17T20:55:00+08:00'),
  (103, 44, 1, 'scores/1001/original/p1.jpg', 'scores/1001/versions/44/pages/p1.png',
   '{"width":3000,"height":4000,"dpi":300}'::jsonb, '2026-12-17T21:40:00+08:00'),
  (104, 44, 2, 'scores/1001/original/p2.jpg', 'scores/1001/versions/44/pages/p2.png',
   '{"width":3000,"height":4000,"dpi":300}'::jsonb, '2026-12-17T21:40:00+08:00')
ON CONFLICT DO NOTHING;

-- ----------------------------------------------------------------------------
-- 音乐事件（v4 当前版本，8 小节 46 个音符；低置信度与原型一致）
-- ----------------------------------------------------------------------------
INSERT INTO music_events (id, score_version_id, page_number, measure_number, staff_number,
                          voice_number, event_index, event_type, pitch, octave, onset, duration,
                          accidental, confidence)
VALUES
(9001, 44, 1, 1, 1, 1, 0, 'note', 'D', 5, 0, 1, 0, NULL),
(9002, 44, 1, 1, 2, 1, 0, 'note', 'G', 3, 0, 1, 0, NULL),
(9003, 44, 1, 2, 1, 1, 0, 'note', 'G', 4, 0, 0.5, 0, NULL),
(9004, 44, 1, 2, 1, 1, 1, 'note', 'A', 4, 0.5, 0.5, 0, NULL),
(9005, 44, 1, 2, 1, 1, 2, 'note', 'B', 4, 1, 0.5, 0, NULL),
(9006, 44, 1, 2, 1, 1, 3, 'note', 'C', 5, 1.5, 0.5, 0, NULL),
(9007, 44, 1, 2, 1, 1, 4, 'note', 'D', 5, 2, 0.5, 0, NULL),
(9008, 44, 1, 2, 1, 1, 5, 'note', 'G', 4, 2.5, 0.5, 0, NULL),
(9009, 44, 1, 2, 2, 1, 0, 'note', 'G', 2, 0, 1, 0, NULL),
(9010, 44, 1, 2, 2, 1, 1, 'note', 'D', 3, 1, 1, 0, NULL),
(9011, 44, 1, 2, 2, 1, 2, 'note', 'B', 3, 2, 1, 0, NULL),
(9012, 44, 1, 3, 1, 1, 0, 'note', 'A', 4, 0, 1, 0, NULL),
(9013, 44, 1, 3, 1, 1, 1, 'note', 'B', 4, 1, 1, 0, 0.58),
(9014, 44, 1, 3, 1, 1, 2, 'note', 'C', 5, 2, 1, 0, NULL),
(9015, 44, 1, 3, 2, 1, 0, 'note', 'D', 3, 0, 1, 0, NULL),
(9016, 44, 1, 3, 2, 1, 1, 'note', 'F', 3, 1, 1, 1, NULL),
(9017, 44, 1, 3, 2, 1, 2, 'note', 'A', 3, 2, 1, 0, NULL),
(9018, 44, 1, 4, 1, 1, 0, 'note', 'D', 5, 0, 1, 0, NULL),
(9019, 44, 1, 4, 1, 1, 1, 'note', 'G', 5, 1, 1, 0, NULL),
(9020, 44, 1, 4, 1, 1, 2, 'note', 'F', 5, 2, 1, 1, 0.72),
(9021, 44, 1, 4, 2, 1, 0, 'note', 'G', 2, 0, 1, 0, NULL),
(9022, 44, 1, 4, 2, 1, 1, 'note', 'D', 3, 1, 1, 0, NULL),
(9023, 44, 1, 4, 2, 1, 2, 'note', 'B', 3, 2, 1, 0, NULL),
(9024, 44, 1, 5, 1, 1, 0, 'note', 'E', 5, 0, 0.5, 0, NULL),
(9025, 44, 1, 5, 1, 1, 1, 'note', 'D', 5, 0.5, 0.5, 0, NULL),
(9026, 44, 1, 5, 1, 1, 2, 'note', 'C', 5, 1, 0.5, 0, NULL),
(9027, 44, 1, 5, 1, 1, 3, 'note', 'B', 4, 1.5, 0.5, 0, NULL),
(9028, 44, 1, 5, 1, 1, 4, 'note', 'A', 4, 2, 0.5, 0, 0.66),
(9029, 44, 1, 5, 1, 1, 5, 'note', 'G', 4, 2.5, 0.5, 0, NULL),
(9030, 44, 1, 5, 2, 1, 0, 'note', 'C', 3, 0, 1, 0, NULL),
(9031, 44, 1, 5, 2, 1, 1, 'note', 'G', 3, 1, 1, 0, NULL),
(9032, 44, 1, 5, 2, 1, 2, 'note', 'E', 3, 2, 1, 0, NULL),
(9033, 44, 1, 6, 1, 1, 0, 'note', 'F', 4, 0, 1, 1, NULL),
(9034, 44, 1, 6, 1, 1, 1, 'note', 'G', 4, 1, 1, 0, NULL),
(9035, 44, 1, 6, 1, 1, 2, 'note', 'A', 4, 2, 1, 0, NULL),
(9036, 44, 1, 6, 2, 1, 0, 'note', 'D', 3, 0, 1, 0, NULL),
(9037, 44, 1, 6, 2, 1, 1, 'note', 'A', 3, 1, 1, 0, NULL),
(9038, 44, 1, 6, 2, 1, 2, 'note', 'F', 3, 2, 1, 1, NULL),
(9039, 44, 1, 7, 1, 1, 0, 'note', 'B', 4, 0, 1, 0, NULL),
(9040, 44, 1, 7, 1, 1, 1, 'note', 'A', 4, 1, 1, 0, NULL),
(9041, 44, 1, 7, 1, 1, 2, 'note', 'G', 4, 2, 1, 0, NULL),
(9042, 44, 1, 7, 2, 1, 0, 'note', 'G', 2, 0, 1, 0, NULL),
(9043, 44, 1, 7, 2, 1, 1, 'note', 'D', 3, 1, 1, 0, 0.70),
(9044, 44, 1, 7, 2, 1, 2, 'note', 'B', 3, 2, 1, 0, NULL),
(9045, 44, 1, 8, 1, 1, 0, 'note', 'G', 4, 0, 3, 0, NULL),
(9046, 44, 1, 8, 2, 1, 0, 'note', 'G', 2, 0, 3, 0, NULL)
ON CONFLICT DO NOTHING;

-- ----------------------------------------------------------------------------
-- 曲目进度 / 播放记录 / 学习目标
-- ----------------------------------------------------------------------------
INSERT INTO piece_progress (id, user_id, score_id, first_practiced_at, last_practiced_at,
                            practice_count, total_practice_seconds, best_score, latest_score,
                            learning_status, updated_at)
VALUES (1, 1, 1001, '2026-12-15T20:00:00+08:00', '2026-12-17T21:40:00+08:00',
        12, 1500, NULL, NULL, 'learning', '2026-12-17T21:40:00+08:00')
ON CONFLICT DO NOTHING;

INSERT INTO playback_sessions (id, user_id, score_id, score_version_id, playback_type, tempo,
                               selected_voices, started_at, ended_at)
VALUES (1, 1, 1001, 44, 'loop', 96,
        '{"treble": true, "bass": true, "solo": null, "loop": {"from": 3, "to": 3}}'::jsonb,
        '2026-12-19T09:12:00+08:00', '2026-12-19T09:14:00+08:00')
ON CONFLICT DO NOTHING;

INSERT INTO learning_goals (id, user_id, goal_type, target_value, period, start_date, end_date,
                            score_id, status, created_at)
VALUES (1, 1, 'daily_minutes', 20, 'day', '2026-12-19', '2026-12-19', NULL, 'active',
        '2026-12-19T08:00:00+08:00')
ON CONFLICT DO NOTHING;

-- ----------------------------------------------------------------------------
-- 重置序列，避免后续 INSERT 与演示数据主键冲突
-- ----------------------------------------------------------------------------
SELECT setval(pg_get_serial_sequence('users', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM users), 1), true);
SELECT setval(pg_get_serial_sequence('user_settings', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM user_settings), 1), true);
SELECT setval(pg_get_serial_sequence('consent_records', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM consent_records), 1), true);
SELECT setval(pg_get_serial_sequence('learning_profiles', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM learning_profiles), 1), true);
SELECT setval(pg_get_serial_sequence('scores', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM scores), 1), true);
SELECT setval(pg_get_serial_sequence('score_tags', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM score_tags), 1), true);
SELECT setval(pg_get_serial_sequence('score_versions', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM score_versions), 1), true);
SELECT setval(pg_get_serial_sequence('score_pages', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM score_pages), 1), true);
SELECT setval(pg_get_serial_sequence('music_events', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM music_events), 1), true);
SELECT setval(pg_get_serial_sequence('piece_progress', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM piece_progress), 1), true);
SELECT setval(pg_get_serial_sequence('playback_sessions', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM playback_sessions), 1), true);
SELECT setval(pg_get_serial_sequence('learning_goals', 'id'), GREATEST((SELECT COALESCE(MAX(id), 1) FROM learning_goals), 1), true);
