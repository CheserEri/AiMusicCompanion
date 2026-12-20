-- ============================================================================
-- verify.sql · 架构校验脚本
-- 执行：./db/migrate.sh verify（或 psql -d ai_music -v ON_ERROR_STOP=1 -f db/verify.sql）
-- 任何一项不满足都会抛异常并中止；全部通过时输出 NOTICE 摘要。
-- ============================================================================

DO $$
DECLARE
  expected_tables text[] := ARRAY[
    'users', 'user_settings', 'consent_records',
    'scores', 'score_versions', 'score_pages', 'music_events', 'score_tags',
    'audio_assets', 'ai_tasks', 'ai_task_results', 'playback_sessions',
    'practice_sessions', 'alignment_results', 'performance_reports', 'performance_errors',
    'learning_profiles', 'piece_progress', 'learning_goals', 'practice_recommendations',
    'data_operations', 'audit_logs', 'usage_records'
  ];
  expected_triggers text[] := ARRAY[
    'trg_users_updated_at', 'trg_user_settings_updated_at', 'trg_scores_updated_at',
    'trg_learning_profiles_updated_at', 'trg_piece_progress_updated_at',
    'trg_score_versions_append_only', 'trg_score_pages_append_only',
    'trg_music_events_append_only', 'trg_performance_reports_append_only'
  ];
  missing text;
  n integer;
  v "char";
BEGIN
  -- 1) 扩展
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'citext') THEN
    RAISE EXCEPTION '缺少扩展 citext';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_trgm') THEN
    RAISE EXCEPTION '缺少扩展 pg_trgm';
  END IF;

  -- 2) 23 张业务表齐全
  SELECT string_agg(x, ', ') INTO missing
  FROM unnest(expected_tables) AS t(x)
  WHERE NOT EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_type = 'BASE TABLE' AND table_name = x
  );
  IF missing IS NOT NULL THEN
    RAISE EXCEPTION '缺少数据表：%', missing;
  END IF;

  -- 3) 每张业务表都有主键
  SELECT count(*) INTO n
  FROM pg_class c
  JOIN pg_namespace ns ON ns.oid = c.relnamespace
  WHERE ns.nspname = 'public' AND c.relkind = 'r' AND c.relname = ANY (expected_tables)
    AND NOT EXISTS (
      SELECT 1 FROM pg_constraint k WHERE k.conrelid = c.oid AND k.contype = 'p'
    );
  IF n > 0 THEN
    RAISE EXCEPTION '有 % 张业务表缺少主键', n;
  END IF;

  -- 4) 触发器齐全（5 个 updated_at + 4 个追加写保护）
  SELECT string_agg(x, ', ') INTO missing
  FROM unnest(expected_triggers) AS t(x)
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_trigger tg
    JOIN pg_class c ON c.oid = tg.tgrelid
    JOIN pg_namespace ns ON ns.oid = c.relnamespace
    WHERE ns.nspname = 'public' AND tg.tgname = x AND NOT tg.tgisinternal
  );
  IF missing IS NOT NULL THEN
    RAISE EXCEPTION '缺少触发器：%', missing;
  END IF;

  -- 5) 追加写保护触发器必须存在且为 BEFORE UPDATE
  SELECT string_agg(x, ', ') INTO missing
  FROM unnest(ARRAY[
    'trg_score_versions_append_only', 'trg_score_pages_append_only',
    'trg_music_events_append_only', 'trg_performance_reports_append_only'
  ]) AS t(x)
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_trigger tg
    WHERE tg.tgname = x AND NOT tg.tgisinternal
      AND (tg.tgtype & 1) = 1   -- ROW
      AND (tg.tgtype & 2) = 2   -- BEFORE
      AND (tg.tgtype & 16) = 16 -- UPDATE
  );
  IF missing IS NOT NULL THEN
    RAISE EXCEPTION '追加写保护触发器定义不符合预期：%', missing;
  END IF;

  -- 6) 关键外键删除行为
  SELECT confdeltype INTO v FROM pg_constraint
   WHERE conname = 'fk_practice_sessions_version' AND contype = 'f';
  IF v IS DISTINCT FROM 'a' THEN
    RAISE EXCEPTION 'fk_practice_sessions_version 必须为 NO ACTION（实际 %）', v;
  END IF;

  SELECT confdeltype INTO v FROM pg_constraint
   WHERE conname = 'fk_errors_version' AND contype = 'f';
  IF v IS DISTINCT FROM 'a' THEN
    RAISE EXCEPTION 'fk_errors_version 必须为 NO ACTION（实际 %）', v;
  END IF;

  -- 6.1) 历史版本外键必须延迟到提交时校验，才能同时支持
  --      「禁止单独删版本」与「整曲级联删除」
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'fk_practice_sessions_version' AND contype = 'f'
      AND condeferrable AND condeferred
  ) THEN
    RAISE EXCEPTION 'fk_practice_sessions_version 必须为 DEFERRABLE INITIALLY DEFERRED';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'fk_errors_version' AND contype = 'f'
      AND condeferrable AND condeferred
  ) THEN
    RAISE EXCEPTION 'fk_errors_version 必须为 DEFERRABLE INITIALLY DEFERRED';
  END IF;

  SELECT confdeltype INTO v FROM pg_constraint
   WHERE conname = 'fk_consent_user' AND contype = 'f';
  IF v IS DISTINCT FROM 'r' THEN
    RAISE EXCEPTION 'fk_consent_user 必须为 RESTRICT（实际 %）', v;
  END IF;

  SELECT confdeltype INTO v FROM pg_constraint
   WHERE conname = 'fk_data_operations_user' AND contype = 'f';
  IF v IS DISTINCT FROM 'n' THEN
    RAISE EXCEPTION 'fk_data_operations_user 必须为 SET NULL（实际 %）', v;
  END IF;

  -- 7) 评分规则：只有 ok 才允许存在总分
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'ck_reports_score_rule' AND contype = 'c'
  ) THEN
    RAISE EXCEPTION '缺少约束 ck_reports_score_rule';
  END IF;

  RAISE NOTICE 'verify 通过：23 张业务表、9 个触发器、关键外键与评分约束均符合预期';
END;
$$;
