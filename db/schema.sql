-- ============================================================================
-- AI Music Companion · schema.sql
-- 由 db/migrations/*.sql 自动汇总生成，请勿手工编辑。
-- 重新生成：./db/migrate.sh schema
-- 目标数据库：PostgreSQL 16+
-- 用法：createdb ai_music && psql -d ai_music -v ON_ERROR_STOP=1 -f db/schema.sql
-- ============================================================================

BEGIN;

-- >>> 0001_init_schema.sql
-- ============================================================================
-- 0001_init_schema.sql
-- AI Music Companion · 初始架构（23 张业务表 + 索引 + 注释）
-- 目标数据库：PostgreSQL 16+
-- 依赖扩展：citext、pg_trgm
-- 设计来源：docs/data-model.html（数据模型 ER）
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS citext;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- ============================================================================
-- 域 1 · 身份与设置
-- ============================================================================

CREATE TABLE IF NOT EXISTS users (
  id            bigserial PRIMARY KEY,
  email         citext NOT NULL,
  username      text,
  password_hash text NOT NULL,
  status        text NOT NULL DEFAULT 'active',
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now(),
  deleted_at    timestamptz,
  CONSTRAINT uq_users_email UNIQUE (email),
  CONSTRAINT ck_users_status CHECK (status IN ('active', 'disabled', 'pending_deletion')),
  CONSTRAINT ck_users_email_shape CHECK (position('@' IN email::text) > 1),
  CONSTRAINT ck_users_username_len CHECK (username IS NULL OR char_length(btrim(username)) BETWEEN 1 AND 80)
);
COMMENT ON TABLE users IS '用户账户。注销走软删 + 冷静期，物理清理由 data_operations 驱动。';
COMMENT ON COLUMN users.password_hash IS 'Argon2id 哈希，禁止存明文或可逆加密';

CREATE TABLE IF NOT EXISTS user_settings (
  id                    bigserial PRIMARY KEY,
  user_id               bigint NOT NULL,
  default_instrument    text NOT NULL DEFAULT 'piano',
  default_practice_mode text,
  default_tempo         integer NOT NULL DEFAULT 90,
  audio_input_device    text,
  midi_input_device     text,
  audio_save_preference text NOT NULL DEFAULT 'ask',
  notification_prefs    jsonb NOT NULL DEFAULT '{}'::jsonb,
  privacy_prefs         jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_user_settings_user UNIQUE (user_id),
  CONSTRAINT fk_user_settings_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT ck_user_settings_tempo CHECK (default_tempo BETWEEN 20 AND 300),
  CONSTRAINT ck_user_settings_save CHECK (audio_save_preference IN ('always', 'ask', 'never')),
  CONSTRAINT ck_user_settings_mode CHECK (
    default_practice_mode IS NULL OR default_practice_mode IN ('free', 'follow', 'fix', 'drill')
  ),
  CONSTRAINT ck_user_settings_json CHECK (
    jsonb_typeof(notification_prefs) = 'object' AND jsonb_typeof(privacy_prefs) = 'object'
  )
);
COMMENT ON TABLE user_settings IS '用户设置，与 users 一对一';

CREATE TABLE IF NOT EXISTS consent_records (
  id              bigserial PRIMARY KEY,
  user_id         bigint NOT NULL,
  consent_type    text NOT NULL,
  consent_version text NOT NULL,
  granted         boolean NOT NULL,
  granted_at      timestamptz,
  revoked_at      timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_consent_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE RESTRICT,
  CONSTRAINT ck_consent_type CHECK (consent_type IN ('processing', 'training', 'analytics')),
  CONSTRAINT ck_consent_revoked CHECK (granted OR revoked_at IS NOT NULL),
  CONSTRAINT ck_consent_window CHECK (revoked_at IS NULL OR granted_at IS NULL OR revoked_at >= granted_at)
);
COMMENT ON TABLE consent_records IS '授权记录（含模型训练授权）。撤回授权不删除历史，账户物理清理前需按合规政策处理';
COMMENT ON COLUMN consent_records.consent_type IS 'processing 为核心功能必需；training 默认关闭，可随时撤回';

CREATE INDEX IF NOT EXISTS idx_consent_user_type ON consent_records (user_id, consent_type, created_at DESC);

-- ============================================================================
-- 域 2 · 曲目与乐谱
-- ============================================================================

CREATE TABLE IF NOT EXISTS scores (
  id              bigserial PRIMARY KEY,
  user_id         bigint NOT NULL,
  title           text NOT NULL,
  composer        text,
  instrument      text NOT NULL DEFAULT 'piano',
  difficulty      text,
  learning_status text NOT NULL DEFAULT 'not_started',
  status          text NOT NULL DEFAULT 'pending_upload',
  description     text,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now(),
  archived_at     timestamptz,
  deleted_at      timestamptz,
  CONSTRAINT fk_scores_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT ck_scores_title CHECK (char_length(btrim(title)) BETWEEN 1 AND 200),
  CONSTRAINT ck_scores_instrument CHECK (char_length(btrim(instrument)) > 0),
  CONSTRAINT ck_scores_difficulty CHECK (difficulty IS NULL OR difficulty IN ('beginner', 'intermediate', 'advanced')),
  CONSTRAINT ck_scores_learning CHECK (learning_status IN ('not_started', 'learning', 'consolidating', 'mastered')),
  CONSTRAINT ck_scores_status CHECK (
    status IN ('pending_upload', 'pending_recognition', 'recognizing', 'to_verify',
               'needs_correction', 'confirmed', 'archived', 'failed')
  ),
  CONSTRAINT ck_scores_archived CHECK (status <> 'archived' OR archived_at IS NOT NULL)
);
COMMENT ON TABLE scores IS '曲目：唯一核心聚合对象，原始资源、版本、演奏与练习记录都挂在其下';
COMMENT ON COLUMN scores.instrument IS 'V1.0 仅 piano；保留 text 以便 V1.1 扩展其他乐器';
COMMENT ON COLUMN scores.status IS '乐谱状态机；识别失败的具体原因记录在 ai_tasks.error_code';
COMMENT ON COLUMN scores.deleted_at IS '软删标记；异步清理任务完成后再物理删除';

CREATE TABLE IF NOT EXISTS score_versions (
  id                      bigserial PRIMARY KEY,
  score_id                bigint NOT NULL,
  version_number          integer NOT NULL,
  version_type            text NOT NULL,
  source_type             text NOT NULL,
  musicxml_object_key     text,
  midi_object_key         text,
  recognition_model       text,
  model_version           text,
  recognition_confidence  numeric(4, 3),
  change_summary          text,
  created_at              timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_score_versions_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE CASCADE,
  CONSTRAINT uq_score_versions_number UNIQUE (score_id, version_number),
  CONSTRAINT ck_score_versions_number CHECK (version_number > 0),
  CONSTRAINT ck_score_versions_type CHECK (
    version_type IN ('original', 'ai_initial', 'user_revision', 'user_confirmed', 'edited')
  ),
  CONSTRAINT ck_score_versions_source CHECK (source_type IN ('image', 'pdf', 'musicxml', 'midi', 'audio')),
  CONSTRAINT ck_score_versions_confidence CHECK (
    recognition_confidence IS NULL OR recognition_confidence BETWEEN 0 AND 1
  ),
  CONSTRAINT ck_score_versions_model CHECK (
    (recognition_model IS NULL) = (model_version IS NULL)
  )
);
COMMENT ON TABLE score_versions IS '乐谱版本：只增不改（0002 的触发器禁止 UPDATE），确认/修订均生成新版本';
COMMENT ON COLUMN score_versions.recognition_model IS 'AI 识别模型名；与 model_version 成对出现，用于结果追溯';
COMMENT ON COLUMN score_versions.recognition_confidence IS '平均置信度 0–1；仅 AI 产出/修订版本有值';

CREATE TABLE IF NOT EXISTS score_pages (
  id                          bigserial PRIMARY KEY,
  score_version_id            bigint NOT NULL,
  page_number                 integer NOT NULL,
  original_image_object_key   text,
  rendered_image_object_key   text,
  page_metadata               jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at                  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_score_pages_version FOREIGN KEY (score_version_id) REFERENCES score_versions (id) ON DELETE CASCADE,
  CONSTRAINT uq_score_pages UNIQUE (score_version_id, page_number),
  CONSTRAINT ck_score_pages_number CHECK (page_number > 0),
  CONSTRAINT ck_score_pages_meta CHECK (jsonb_typeof(page_metadata) = 'object')
);
COMMENT ON TABLE score_pages IS '原始页面资源；原始图片与识别结果分开保存，编辑乐谱不修改原图';

CREATE TABLE IF NOT EXISTS music_events (
  id                bigserial PRIMARY KEY,
  score_version_id  bigint NOT NULL,
  page_number       integer NOT NULL,
  measure_number    integer NOT NULL,
  staff_number      smallint NOT NULL,
  voice_number      smallint NOT NULL DEFAULT 1,
  event_index       integer NOT NULL,
  event_type        text NOT NULL,
  pitch             char(1),
  octave            smallint,
  onset             numeric(8, 4) NOT NULL,
  duration          numeric(8, 4) NOT NULL,
  accidental        smallint NOT NULL DEFAULT 0,
  confidence        numeric(4, 3),
  source_region     jsonb,
  CONSTRAINT fk_music_events_version FOREIGN KEY (score_version_id) REFERENCES score_versions (id) ON DELETE CASCADE,
  CONSTRAINT uq_music_events UNIQUE (score_version_id, staff_number, measure_number, event_index),
  CONSTRAINT ck_music_events_page CHECK (page_number > 0),
  CONSTRAINT ck_music_events_measure CHECK (measure_number >= 0),
  CONSTRAINT ck_music_events_staff CHECK (staff_number IN (1, 2)),
  CONSTRAINT ck_music_events_voice CHECK (voice_number > 0),
  CONSTRAINT ck_music_events_index CHECK (event_index >= 0),
  CONSTRAINT ck_music_events_type CHECK (event_type IN ('note', 'rest', 'tie', 'slur')),
  CONSTRAINT ck_music_events_pitch CHECK (pitch IS NULL OR pitch IN ('C', 'D', 'E', 'F', 'G', 'A', 'B')),
  CONSTRAINT ck_music_events_octave CHECK (octave IS NULL OR octave BETWEEN 0 AND 9),
  CONSTRAINT ck_music_events_onset CHECK (onset >= 0),
  CONSTRAINT ck_music_events_duration CHECK (duration > 0),
  CONSTRAINT ck_music_events_accidental CHECK (accidental IN (-1, 0, 1)),
  CONSTRAINT ck_music_events_confidence CHECK (confidence IS NULL OR confidence BETWEEN 0 AND 1),
  CONSTRAINT ck_music_events_note_shape CHECK (
    event_type <> 'note' OR (pitch IS NOT NULL AND octave IS NOT NULL)
  ),
  CONSTRAINT ck_music_events_region CHECK (source_region IS NULL OR jsonb_typeof(source_region) = 'object')
);
COMMENT ON TABLE music_events IS '音符级音乐事件；错误定位与高亮的锚点，随版本不可变';
COMMENT ON COLUMN music_events.staff_number IS '1 = 右手（高音谱表），2 = 左手（低音谱表）';
COMMENT ON COLUMN music_events.confidence IS '低于阈值（默认 0.75）进入校验清单；不隐藏不确定结果';
COMMENT ON COLUMN music_events.source_region IS '原图坐标（如 {x,y,w,h}），用于原图与数字谱联动';

CREATE TABLE IF NOT EXISTS score_tags (
  id         bigserial PRIMARY KEY,
  score_id   bigint NOT NULL,
  tag        text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_score_tags_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE CASCADE,
  CONSTRAINT uq_score_tags UNIQUE (score_id, tag),
  CONSTRAINT ck_score_tags_len CHECK (char_length(btrim(tag)) BETWEEN 1 AND 32)
);
COMMENT ON TABLE score_tags IS '曲目标签';

-- ============================================================================
-- 域 3 · AI 任务与文件
-- ============================================================================

CREATE TABLE IF NOT EXISTS audio_assets (
  id                      bigserial PRIMARY KEY,
  user_id                 bigint NOT NULL,
  score_id                bigint,
  purpose                 text NOT NULL,
  storage_object_key      text NOT NULL,
  original_filename       text,
  mime_type               text NOT NULL,
  duration                numeric(10, 3),
  sample_rate             integer,
  channels                smallint,
  file_size               bigint,
  audio_quality_metadata  jsonb NOT NULL DEFAULT '{}'::jsonb,
  retention_policy        text NOT NULL DEFAULT 'keep',
  created_at              timestamptz NOT NULL DEFAULT now(),
  deleted_at              timestamptz,
  CONSTRAINT fk_audio_assets_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_audio_assets_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE SET NULL,
  CONSTRAINT uq_audio_assets_key UNIQUE (storage_object_key),
  CONSTRAINT ck_audio_assets_purpose CHECK (purpose IN ('upload', 'practice_recording')),
  CONSTRAINT ck_audio_assets_mime CHECK (char_length(btrim(mime_type)) > 0),
  CONSTRAINT ck_audio_assets_duration CHECK (duration IS NULL OR duration >= 0),
  CONSTRAINT ck_audio_assets_rate CHECK (sample_rate IS NULL OR sample_rate > 0),
  CONSTRAINT ck_audio_assets_channels CHECK (channels IS NULL OR channels > 0),
  CONSTRAINT ck_audio_assets_size CHECK (file_size IS NULL OR file_size >= 0),
  CONSTRAINT ck_audio_assets_retention CHECK (retention_policy IN ('keep', 'delete_after_30d', 'user_deleted')),
  CONSTRAINT ck_audio_assets_quality CHECK (jsonb_typeof(audio_quality_metadata) = 'object')
);
COMMENT ON TABLE audio_assets IS '音频资源：purpose 区分上传音频与练习录音，二者生命周期不同';
COMMENT ON COLUMN audio_assets.audio_quality_metadata IS '噪声 / 削波 / 混响评估，评价置信度不足时作为拒评依据';
COMMENT ON COLUMN audio_assets.retention_policy IS 'delete_after_30d 由清理任务执行；user_deleted 表示用户主动删除';

CREATE TABLE IF NOT EXISTS ai_tasks (
  id               bigserial PRIMARY KEY,
  user_id          bigint NOT NULL,
  score_id         bigint,
  task_type        text NOT NULL,
  status           text NOT NULL DEFAULT 'queued',
  progress         smallint NOT NULL DEFAULT 0,
  input_asset_id   bigint,
  model_name       text,
  model_version    text,
  parameters       jsonb NOT NULL DEFAULT '{}'::jsonb,
  error_code       text,
  error_message    text,
  idempotency_key  text,
  started_at       timestamptz,
  finished_at      timestamptz,
  created_at       timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_ai_tasks_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_ai_tasks_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE CASCADE,
  CONSTRAINT fk_ai_tasks_asset FOREIGN KEY (input_asset_id) REFERENCES audio_assets (id) ON DELETE SET NULL,
  CONSTRAINT uq_ai_tasks_idempotency UNIQUE (idempotency_key),
  CONSTRAINT ck_ai_tasks_type CHECK (
    task_type IN ('omr', 'audio_transcribe', 'evaluation', 'export', 'deletion')
  ),
  CONSTRAINT ck_ai_tasks_status CHECK (
    status IN ('queued', 'running', 'succeeded', 'failed', 'cancelled')
  ),
  CONSTRAINT ck_ai_tasks_progress CHECK (progress BETWEEN 0 AND 100),
  CONSTRAINT ck_ai_tasks_params CHECK (jsonb_typeof(parameters) = 'object'),
  CONSTRAINT ck_ai_tasks_error CHECK (
    status <> 'failed' OR (error_code IS NOT NULL AND char_length(btrim(error_code)) > 0)
  ),
  CONSTRAINT ck_ai_tasks_finished CHECK (finished_at IS NULL OR started_at IS NULL OR finished_at >= started_at)
);
COMMENT ON TABLE ai_tasks IS 'AI 异步任务：queued → running → succeeded / failed / cancelled';
COMMENT ON COLUMN ai_tasks.parameters IS '识别参数（如 low_confidence_threshold），必须落库以便复现';
COMMENT ON COLUMN ai_tasks.idempotency_key IS '防重复提交；重复请求返回同一任务';
COMMENT ON COLUMN ai_tasks.error_code IS '稳定错误码（如 IMAGE_QUALITY_LOW），前端据此给出引导';

CREATE TABLE IF NOT EXISTS ai_task_results (
  id                 bigserial PRIMARY KEY,
  task_id            bigint NOT NULL,
  result_type        text NOT NULL,
  result_object_key  text NOT NULL,
  result_metadata    jsonb NOT NULL DEFAULT '{}'::jsonb,
  confidence         numeric(4, 3),
  created_at         timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_ai_task_results_task FOREIGN KEY (task_id) REFERENCES ai_tasks (id) ON DELETE CASCADE,
  CONSTRAINT ck_ai_task_results_type CHECK (
    result_type IN ('musicxml', 'midi', 'report', 'archive')
  ),
  CONSTRAINT ck_ai_task_results_key CHECK (char_length(btrim(result_object_key)) > 0),
  CONSTRAINT ck_ai_task_results_conf CHECK (confidence IS NULL OR confidence BETWEEN 0 AND 1),
  CONSTRAINT ck_ai_task_results_meta CHECK (jsonb_typeof(result_metadata) = 'object')
);
COMMENT ON TABLE ai_task_results IS '任务产出文件；AI 中间结果按保留策略清理';

CREATE TABLE IF NOT EXISTS playback_sessions (
  id                bigserial PRIMARY KEY,
  user_id           bigint NOT NULL,
  score_id          bigint NOT NULL,
  score_version_id  bigint NOT NULL,
  playback_type     text NOT NULL,
  tempo             integer NOT NULL,
  selected_voices   jsonb NOT NULL DEFAULT '{}'::jsonb,
  started_at        timestamptz NOT NULL DEFAULT now(),
  ended_at          timestamptz,
  CONSTRAINT fk_playback_sessions_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_playback_sessions_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE CASCADE,
  CONSTRAINT fk_playback_sessions_version FOREIGN KEY (score_version_id) REFERENCES score_versions (id) ON DELETE CASCADE,
  CONSTRAINT ck_playback_sessions_type CHECK (playback_type IN ('full', 'loop', 'single_voice')),
  CONSTRAINT ck_playback_sessions_tempo CHECK (tempo BETWEEN 20 AND 300),
  CONSTRAINT ck_playback_sessions_voices CHECK (jsonb_typeof(selected_voices) = 'object'),
  CONSTRAINT ck_playback_sessions_window CHECK (ended_at IS NULL OR ended_at >= started_at)
);
COMMENT ON TABLE playback_sessions IS '自动演奏记录；不参与评分，仅用于统计与继续上次';

-- ============================================================================
-- 域 4 · 练习与评价
-- ============================================================================

CREATE TABLE IF NOT EXISTS practice_sessions (
  id                  bigserial PRIMARY KEY,
  user_id             bigint NOT NULL,
  score_id            bigint NOT NULL,
  score_version_id    bigint NOT NULL,
  input_type          text NOT NULL,
  practice_mode       text NOT NULL,
  target_tempo        integer,
  actual_tempo        integer,
  started_at          timestamptz NOT NULL DEFAULT now(),
  ended_at            timestamptz,
  total_duration      integer,
  effective_duration  integer,
  audio_asset_id      bigint,
  status              text NOT NULL DEFAULT 'in_progress',
  CONSTRAINT fk_practice_sessions_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_practice_sessions_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE CASCADE,
  -- NO ACTION + 延迟到事务提交时校验：
  -- 阻止单独删除仍有练习记录的版本；但允许删除整个曲目时，
  -- 版本与 practice_sessions 在同一事务中级联清理后再统一校验。
  CONSTRAINT fk_practice_sessions_version FOREIGN KEY (score_version_id)
    REFERENCES score_versions (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  CONSTRAINT fk_practice_sessions_audio FOREIGN KEY (audio_asset_id) REFERENCES audio_assets (id) ON DELETE SET NULL,
  CONSTRAINT ck_practice_sessions_input CHECK (input_type IN ('midi', 'microphone')),
  CONSTRAINT ck_practice_sessions_mode CHECK (practice_mode IN ('free', 'follow', 'fix', 'drill')),
  CONSTRAINT ck_practice_sessions_target CHECK (target_tempo IS NULL OR target_tempo BETWEEN 20 AND 300),
  CONSTRAINT ck_practice_sessions_actual CHECK (actual_tempo IS NULL OR actual_tempo BETWEEN 20 AND 300),
  CONSTRAINT ck_practice_sessions_total CHECK (total_duration IS NULL OR total_duration >= 0),
  CONSTRAINT ck_practice_sessions_effective CHECK (effective_duration IS NULL OR effective_duration >= 0),
  CONSTRAINT ck_practice_sessions_effective_le_total CHECK (
    effective_duration IS NULL OR total_duration IS NULL OR effective_duration <= total_duration
  ),
  CONSTRAINT ck_practice_sessions_status CHECK (status IN ('in_progress', 'finished', 'aborted')),
  CONSTRAINT ck_practice_sessions_window CHECK (ended_at IS NULL OR ended_at >= started_at)
);
COMMENT ON TABLE practice_sessions IS '单次练习记录：每次练习独立，不覆盖；绑定当时使用的乐谱版本';
COMMENT ON COLUMN practice_sessions.score_version_id IS '历史练习的乐谱版本，NO ACTION 防止版本被单独删除';

CREATE TABLE IF NOT EXISTS alignment_results (
  id                   bigserial PRIMARY KEY,
  practice_session_id  bigint NOT NULL,
  alignment_method     text NOT NULL,
  alignment_confidence numeric(4, 3),
  result_object_key    text,
  created_at           timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_alignment_session FOREIGN KEY (practice_session_id) REFERENCES practice_sessions (id) ON DELETE CASCADE,
  CONSTRAINT uq_alignment_session UNIQUE (practice_session_id),
  CONSTRAINT ck_alignment_method CHECK (alignment_method IN ('dtw', 'online_dtw', 'viterbi')),
  CONSTRAINT ck_alignment_confidence CHECK (alignment_confidence IS NULL OR alignment_confidence BETWEEN 0 AND 1)
);
COMMENT ON TABLE alignment_results IS '演奏与乐谱的对齐结果；置信度过低时后续评价应返回 insufficient_data';
COMMENT ON COLUMN alignment_results.alignment_confidence IS '对齐置信度；低于阈值不得给出评分';

CREATE TABLE IF NOT EXISTS performance_reports (
  id                    bigserial PRIMARY KEY,
  practice_session_id   bigint NOT NULL,
  overall_score         numeric(5, 2),
  note_accuracy         numeric(5, 4),
  rhythm_accuracy       numeric(5, 4),
  completeness          numeric(5, 4),
  tempo_stability       numeric(5, 4),
  evaluation_confidence numeric(4, 3),
  evaluation_status     text NOT NULL,
  summary               text,
  created_at            timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_reports_session FOREIGN KEY (practice_session_id) REFERENCES practice_sessions (id) ON DELETE CASCADE,
  CONSTRAINT uq_reports_session UNIQUE (practice_session_id),
  CONSTRAINT ck_reports_status CHECK (evaluation_status IN ('ok', 'low_quality', 'insufficient_data')),
  CONSTRAINT ck_reports_overall CHECK (overall_score IS NULL OR overall_score BETWEEN 0 AND 100),
  CONSTRAINT ck_reports_note CHECK (note_accuracy IS NULL OR note_accuracy BETWEEN 0 AND 1),
  CONSTRAINT ck_reports_rhythm CHECK (rhythm_accuracy IS NULL OR rhythm_accuracy BETWEEN 0 AND 1),
  CONSTRAINT ck_reports_completeness CHECK (completeness IS NULL OR completeness BETWEEN 0 AND 1),
  CONSTRAINT ck_reports_stability CHECK (tempo_stability IS NULL OR tempo_stability BETWEEN 0 AND 1),
  CONSTRAINT ck_reports_conf CHECK (evaluation_confidence IS NULL OR evaluation_confidence BETWEEN 0 AND 1),
  -- 只有评价可信时才允许存在总分；低质量/数据不足必须为空，避免"假分"
  CONSTRAINT ck_reports_score_rule CHECK ((evaluation_status = 'ok') = (overall_score IS NOT NULL))
);
COMMENT ON TABLE performance_reports IS '演奏评价报告：四维客观指标 + 总分；报告不可覆盖，只能新增';
COMMENT ON COLUMN performance_reports.overall_score IS 'NULL 表示未评分；由 evaluation_status 说明原因';
COMMENT ON COLUMN performance_reports.note_accuracy IS '0–1 比例：音符准确度';
COMMENT ON COLUMN performance_reports.rhythm_accuracy IS '0–1 比例：节奏准确度';
COMMENT ON COLUMN performance_reports.completeness IS '0–1 比例：完整度';
COMMENT ON COLUMN performance_reports.tempo_stability IS '0–1 比例：速度稳定性';
COMMENT ON COLUMN performance_reports.summary IS 'LLM 只做解释性文本，不得改写客观分数';

CREATE TABLE IF NOT EXISTS performance_errors (
  id                bigserial PRIMARY KEY,
  report_id         bigint NOT NULL,
  score_version_id  bigint NOT NULL,
  measure_number    integer NOT NULL,
  music_event_id    bigint,
  error_type        text NOT NULL,
  expected_pitch    text,
  actual_pitch      text,
  expected_onset    numeric(8, 4),
  actual_onset      numeric(8, 4),
  audio_start_time  numeric(10, 3),
  audio_end_time    numeric(10, 3),
  confidence        numeric(4, 3),
  description       text,
  CONSTRAINT fk_errors_report FOREIGN KEY (report_id) REFERENCES performance_reports (id) ON DELETE CASCADE,
  CONSTRAINT fk_errors_version FOREIGN KEY (score_version_id) REFERENCES score_versions (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  CONSTRAINT fk_errors_event FOREIGN KEY (music_event_id) REFERENCES music_events (id) ON DELETE SET NULL,
  CONSTRAINT ck_errors_measure CHECK (measure_number >= 0),
  CONSTRAINT ck_errors_type CHECK (
    error_type IN ('wrong_note', 'missing', 'extra', 'rhythm', 'pause')
  ),
  CONSTRAINT ck_errors_conf CHECK (confidence IS NULL OR confidence BETWEEN 0 AND 1),
  CONSTRAINT ck_errors_audio_window CHECK (
    audio_start_time IS NULL OR audio_end_time IS NULL OR audio_end_time >= audio_start_time
  )
);
COMMENT ON TABLE performance_errors IS '错误项：绑定报告与当时的乐谱版本，支持点击跳转到小节/录音位置';
COMMENT ON COLUMN performance_errors.score_version_id IS '记录错误发生时的乐谱版本，历史评价可追溯';

-- ============================================================================
-- 域 5 · 学习档案
-- ============================================================================

CREATE TABLE IF NOT EXISTS learning_profiles (
  id                      bigserial PRIMARY KEY,
  user_id                 bigint NOT NULL,
  total_practice_seconds  bigint NOT NULL DEFAULT 0,
  total_practice_count    integer NOT NULL DEFAULT 0,
  total_piece_count       integer NOT NULL DEFAULT 0,
  mastered_piece_count    integer NOT NULL DEFAULT 0,
  current_streak          integer NOT NULL DEFAULT 0,
  updated_at              timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_learning_profiles_user UNIQUE (user_id),
  CONSTRAINT fk_learning_profiles_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT ck_learning_profiles_nonneg CHECK (
    total_practice_seconds >= 0 AND total_practice_count >= 0
    AND total_piece_count >= 0 AND mastered_piece_count >= 0 AND current_streak >= 0
  ),
  CONSTRAINT ck_learning_profiles_mastered CHECK (mastered_piece_count <= total_piece_count)
);
COMMENT ON TABLE learning_profiles IS '长期学习档案：聚合值可由练习历史重算，允许重建';

CREATE TABLE IF NOT EXISTS piece_progress (
  id                      bigserial PRIMARY KEY,
  user_id                 bigint NOT NULL,
  score_id                bigint NOT NULL,
  first_practiced_at      timestamptz,
  last_practiced_at       timestamptz,
  practice_count          integer NOT NULL DEFAULT 0,
  total_practice_seconds  bigint NOT NULL DEFAULT 0,
  best_score              numeric(5, 2),
  latest_score            numeric(5, 2),
  learning_status         text NOT NULL DEFAULT 'not_started',
  updated_at              timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_piece_progress_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_piece_progress_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE CASCADE,
  CONSTRAINT uq_piece_progress UNIQUE (user_id, score_id),
  CONSTRAINT ck_piece_progress_learning CHECK (
    learning_status IN ('not_started', 'learning', 'consolidating', 'mastered')
  ),
  CONSTRAINT ck_piece_progress_counts CHECK (practice_count >= 0 AND total_practice_seconds >= 0),
  CONSTRAINT ck_piece_progress_best CHECK (best_score IS NULL OR best_score BETWEEN 0 AND 100),
  CONSTRAINT ck_piece_progress_latest CHECK (latest_score IS NULL OR latest_score BETWEEN 0 AND 100),
  CONSTRAINT ck_piece_progress_window CHECK (
    last_practiced_at IS NULL OR first_practiced_at IS NULL OR last_practiced_at >= first_practiced_at
  )
);
COMMENT ON TABLE piece_progress IS '曲目档案：练习次数较少时不输出长期薄弱点结论（由应用层判断）';

CREATE TABLE IF NOT EXISTS learning_goals (
  id           bigserial PRIMARY KEY,
  user_id      bigint NOT NULL,
  goal_type    text NOT NULL,
  target_value numeric NOT NULL,
  period       text,
  start_date   date,
  end_date     date,
  score_id     bigint,
  status       text NOT NULL DEFAULT 'active',
  created_at   timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_goals_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_goals_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE SET NULL,
  CONSTRAINT ck_goals_type CHECK (goal_type IN ('daily_minutes', 'weekly_count', 'piece', 'measures')),
  CONSTRAINT ck_goals_target CHECK (target_value > 0),
  CONSTRAINT ck_goals_period CHECK (period IS NULL OR period IN ('day', 'week', 'custom')),
  CONSTRAINT ck_goals_status CHECK (status IN ('active', 'done', 'paused')),
  CONSTRAINT ck_goals_window CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date)
);
COMMENT ON TABLE learning_goals IS '学习目标：按日/周/曲目/小节维度设定';

CREATE TABLE IF NOT EXISTS practice_recommendations (
  id                       bigserial PRIMARY KEY,
  user_id                  bigint NOT NULL,
  score_id                 bigint NOT NULL,
  source_report_id         bigint,
  recommendation_type      text NOT NULL,
  target_measures          integer[] NOT NULL DEFAULT '{}',
  recommendation_content   text NOT NULL,
  status                   text NOT NULL DEFAULT 'pending',
  created_at               timestamptz NOT NULL DEFAULT now(),
  completed_at             timestamptz,
  CONSTRAINT fk_recs_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_recs_score FOREIGN KEY (score_id) REFERENCES scores (id) ON DELETE CASCADE,
  CONSTRAINT fk_recs_report FOREIGN KEY (source_report_id) REFERENCES performance_reports (id) ON DELETE SET NULL,
  CONSTRAINT ck_recs_type CHECK (
    recommendation_type IN ('slow_down', 'loop_measures', 'hands_separate', 'metronome')
  ),
  CONSTRAINT ck_recs_status CHECK (status IN ('pending', 'accepted', 'completed', 'dismissed')),
  CONSTRAINT ck_recs_measures CHECK (
    target_measures IS NULL OR array_position(target_measures, NULL) IS NULL
  ),
  CONSTRAINT ck_recs_content CHECK (char_length(btrim(recommendation_content)) > 0)
);
COMMENT ON TABLE practice_recommendations IS '专项练习建议：必须引用真实错误报告，不得凭空生成';

-- ============================================================================
-- 域 6 · 数据治理
-- ============================================================================

CREATE TABLE IF NOT EXISTS data_operations (
  id                 bigserial PRIMARY KEY,
  user_id            bigint,
  operation_type     text NOT NULL,
  target_type        text NOT NULL,
  target_id          bigint,
  status             text NOT NULL DEFAULT 'queued',
  requested_at       timestamptz NOT NULL DEFAULT now(),
  completed_at       timestamptz,
  result_metadata    jsonb NOT NULL DEFAULT '{}'::jsonb,
  CONSTRAINT fk_data_operations_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL,
  CONSTRAINT ck_data_operations_type CHECK (
    operation_type IN ('export', 'delete_piece', 'delete_recording', 'delete_account')
  ),
  CONSTRAINT ck_data_operations_target CHECK (target_type IN ('score', 'audio_asset', 'account')),
  CONSTRAINT ck_data_operations_status CHECK (status IN ('queued', 'running', 'completed', 'failed')),
  CONSTRAINT ck_data_operations_meta CHECK (jsonb_typeof(result_metadata) = 'object'),
  CONSTRAINT ck_data_operations_window CHECK (completed_at IS NULL OR completed_at >= requested_at)
);
COMMENT ON TABLE data_operations IS '导出 / 删除等数据操作：记录清理范围与进度；user_id 可空以在账户清理后保留审计';
COMMENT ON COLUMN data_operations.result_metadata IS '清理覆盖范围：db / object_storage / ai_results / cache / search_index';

CREATE TABLE IF NOT EXISTS audit_logs (
  id            bigserial PRIMARY KEY,
  user_id       bigint,
  action        text NOT NULL,
  resource_type text,
  resource_id   bigint,
  request_id    text,
  ip_metadata   jsonb,
  created_at    timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_audit_logs_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL,
  CONSTRAINT ck_audit_logs_action CHECK (char_length(btrim(action)) > 0),
  CONSTRAINT ck_audit_logs_ip CHECK (ip_metadata IS NULL OR jsonb_typeof(ip_metadata) = 'object')
);
COMMENT ON TABLE audit_logs IS '安全审计日志：最小必要原则，账户清理后保留匿名化记录';

CREATE TABLE IF NOT EXISTS usage_records (
  id          bigserial PRIMARY KEY,
  user_id     bigint NOT NULL,
  task_id     bigint,
  usage_type  text NOT NULL,
  quantity    numeric(12, 3) NOT NULL,
  unit        text NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_usage_records_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_usage_records_task FOREIGN KEY (task_id) REFERENCES ai_tasks (id) ON DELETE SET NULL,
  CONSTRAINT ck_usage_records_type CHECK (usage_type IN ('omr_pages', 'audio_minutes', 'storage_mb')),
  CONSTRAINT ck_usage_records_quantity CHECK (quantity >= 0),
  CONSTRAINT ck_usage_records_unit CHECK (char_length(btrim(unit)) > 0)
);
COMMENT ON TABLE usage_records IS '内部用量记录：仅用于成本与异常监控，不构成付费/会员语义';

-- ============================================================================
-- 索引（按查询路径设计，覆盖主要外键与列表/定位查询）
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_scores_user_list ON scores (user_id, deleted_at, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_scores_user_status ON scores (user_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_scores_title_trgm ON scores USING gin (title gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_score_versions_score ON score_versions (score_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_music_events_lookup ON music_events (score_version_id, measure_number, onset);

CREATE INDEX IF NOT EXISTS idx_audio_assets_user ON audio_assets (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audio_assets_score ON audio_assets (score_id) WHERE score_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_ai_tasks_user_status ON ai_tasks (user_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ai_tasks_score ON ai_tasks (score_id);
CREATE INDEX IF NOT EXISTS idx_ai_tasks_asset ON ai_tasks (input_asset_id) WHERE input_asset_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_ai_task_results_task ON ai_task_results (task_id);

CREATE INDEX IF NOT EXISTS idx_playback_user ON playback_sessions (user_id, started_at DESC);
CREATE INDEX IF NOT EXISTS idx_playback_score ON playback_sessions (score_id);
CREATE INDEX IF NOT EXISTS idx_playback_version ON playback_sessions (score_version_id);

CREATE INDEX IF NOT EXISTS idx_practice_user_score ON practice_sessions (user_id, score_id, started_at DESC);
CREATE INDEX IF NOT EXISTS idx_practice_score ON practice_sessions (score_id);
CREATE INDEX IF NOT EXISTS idx_practice_version ON practice_sessions (score_version_id);
CREATE INDEX IF NOT EXISTS idx_practice_audio ON practice_sessions (audio_asset_id) WHERE audio_asset_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_errors_report ON performance_errors (report_id, measure_number);
CREATE INDEX IF NOT EXISTS idx_errors_version ON performance_errors (score_version_id, measure_number);
CREATE INDEX IF NOT EXISTS idx_errors_event ON performance_errors (music_event_id) WHERE music_event_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_piece_progress_score ON piece_progress (score_id);
CREATE INDEX IF NOT EXISTS idx_goals_user ON learning_goals (user_id, status);
CREATE INDEX IF NOT EXISTS idx_goals_score ON learning_goals (score_id) WHERE score_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_recs_user ON practice_recommendations (user_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_recs_score ON practice_recommendations (score_id);
CREATE INDEX IF NOT EXISTS idx_recs_report ON practice_recommendations (source_report_id) WHERE source_report_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_data_ops_status ON data_operations (status, requested_at);
CREATE INDEX IF NOT EXISTS idx_data_ops_user ON data_operations (user_id, requested_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_user ON audit_logs (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_usage_user ON usage_records (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_usage_task ON usage_records (task_id) WHERE task_id IS NOT NULL;

-- >>> 0002_integrity_guards.sql
-- ============================================================================
-- 0002_integrity_guards.sql
-- AI Music Companion · 完整性守卫
-- 1) updated_at 自动维护（5 张含 updated_at 的表）
-- 2) 追加写保护：乐谱版本、页面、音乐事件、演奏报告禁止 UPDATE
--    历史不可被后续编辑覆盖；只允许 INSERT（修订 = 新版本）与级联 DELETE
-- ============================================================================

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

COMMENT ON FUNCTION set_updated_at() IS 'BEFORE UPDATE 触发器函数：刷新 updated_at';

CREATE OR REPLACE FUNCTION forbid_row_update()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION '表 % 为追加写（append-only），禁止 UPDATE', TG_TABLE_NAME
    USING ERRCODE = 'P0001',
          HINT = '修改乐谱请创建新的 score_version；历史版本与报告不可覆盖';
END;
$$;

COMMENT ON FUNCTION forbid_row_update() IS 'BEFORE UPDATE 触发器函数：拒绝修改不可变历史记录';

-- ----------------------------------------------------------------------------
-- updated_at 维护
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_users_updated_at ON users;
CREATE TRIGGER trg_users_updated_at
  BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_user_settings_updated_at ON user_settings;
CREATE TRIGGER trg_user_settings_updated_at
  BEFORE UPDATE ON user_settings
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_scores_updated_at ON scores;
CREATE TRIGGER trg_scores_updated_at
  BEFORE UPDATE ON scores
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_learning_profiles_updated_at ON learning_profiles;
CREATE TRIGGER trg_learning_profiles_updated_at
  BEFORE UPDATE ON learning_profiles
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_piece_progress_updated_at ON piece_progress;
CREATE TRIGGER trg_piece_progress_updated_at
  BEFORE UPDATE ON piece_progress
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ----------------------------------------------------------------------------
-- 追加写保护（不可变历史）
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_score_versions_append_only ON score_versions;
CREATE TRIGGER trg_score_versions_append_only
  BEFORE UPDATE ON score_versions
  FOR EACH ROW EXECUTE FUNCTION forbid_row_update();

DROP TRIGGER IF EXISTS trg_score_pages_append_only ON score_pages;
CREATE TRIGGER trg_score_pages_append_only
  BEFORE UPDATE ON score_pages
  FOR EACH ROW EXECUTE FUNCTION forbid_row_update();

DROP TRIGGER IF EXISTS trg_music_events_append_only ON music_events;
CREATE TRIGGER trg_music_events_append_only
  BEFORE UPDATE ON music_events
  FOR EACH ROW EXECUTE FUNCTION forbid_row_update();

DROP TRIGGER IF EXISTS trg_performance_reports_append_only ON performance_reports;
CREATE TRIGGER trg_performance_reports_append_only
  BEFORE UPDATE ON performance_reports
  FOR EACH ROW EXECUTE FUNCTION forbid_row_update();

-- ---------------------------------------------------------------------------
-- 迁移记录（与 migrate.sh 保持一致；重复执行安全）
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS schema_migrations (
  version    text PRIMARY KEY,
  name       text NOT NULL,
  applied_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO schema_migrations (version, name) VALUES ('0001_init_schema', '0001_init_schema.sql') ON CONFLICT (version) DO NOTHING;
INSERT INTO schema_migrations (version, name) VALUES ('0002_integrity_guards', '0002_integrity_guards.sql') ON CONFLICT (version) DO NOTHING;

COMMIT;
