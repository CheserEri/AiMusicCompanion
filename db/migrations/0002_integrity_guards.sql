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
