-- ============================================================================
-- 0002_integrity_guards.down.sql · 回滚完整性守卫
-- 手动执行：psql -d ai_music -v ON_ERROR_STOP=1 -f db/rollback/0002_integrity_guards.down.sql
-- ============================================================================

BEGIN;

DROP TRIGGER IF EXISTS trg_piece_progress_updated_at ON piece_progress;
DROP TRIGGER IF EXISTS trg_learning_profiles_updated_at ON learning_profiles;
DROP TRIGGER IF EXISTS trg_scores_updated_at ON scores;
DROP TRIGGER IF EXISTS trg_user_settings_updated_at ON user_settings;
DROP TRIGGER IF EXISTS trg_users_updated_at ON users;

DROP TRIGGER IF EXISTS trg_performance_reports_append_only ON performance_reports;
DROP TRIGGER IF EXISTS trg_music_events_append_only ON music_events;
DROP TRIGGER IF EXISTS trg_score_pages_append_only ON score_pages;
DROP TRIGGER IF EXISTS trg_score_versions_append_only ON score_versions;

DROP FUNCTION IF EXISTS forbid_row_update();
DROP FUNCTION IF EXISTS set_updated_at();

DELETE FROM schema_migrations WHERE version = '0002_integrity_guards';

COMMIT;
