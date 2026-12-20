-- ============================================================================
-- 0001_init_schema.down.sql · 回滚初始架构（会删除全部业务表与数据）
-- 仅用于开发/回滚场景；生产环境请走备份与数据保留流程。
-- 执行：psql -d ai_music -v ON_ERROR_STOP=1 -f db/rollback/0001_init_schema.down.sql
-- ============================================================================

BEGIN;

DROP TABLE IF EXISTS usage_records CASCADE;
DROP TABLE IF EXISTS audit_logs CASCADE;
DROP TABLE IF EXISTS data_operations CASCADE;

DROP TABLE IF EXISTS practice_recommendations CASCADE;
DROP TABLE IF EXISTS learning_goals CASCADE;
DROP TABLE IF EXISTS piece_progress CASCADE;
DROP TABLE IF EXISTS learning_profiles CASCADE;

DROP TABLE IF EXISTS performance_errors CASCADE;
DROP TABLE IF EXISTS performance_reports CASCADE;
DROP TABLE IF EXISTS alignment_results CASCADE;
DROP TABLE IF EXISTS practice_sessions CASCADE;

DROP TABLE IF EXISTS playback_sessions CASCADE;
DROP TABLE IF EXISTS ai_task_results CASCADE;
DROP TABLE IF EXISTS ai_tasks CASCADE;
DROP TABLE IF EXISTS audio_assets CASCADE;

DROP TABLE IF EXISTS score_tags CASCADE;
DROP TABLE IF EXISTS music_events CASCADE;
DROP TABLE IF EXISTS score_pages CASCADE;
DROP TABLE IF EXISTS score_versions CASCADE;
DROP TABLE IF EXISTS scores CASCADE;

DROP TABLE IF EXISTS consent_records CASCADE;
DROP TABLE IF EXISTS user_settings CASCADE;
DROP TABLE IF EXISTS users CASCADE;

DROP FUNCTION IF EXISTS forbid_row_update();
DROP FUNCTION IF EXISTS set_updated_at();

DELETE FROM schema_migrations WHERE version IN ('0001_init_schema', '0002_integrity_guards');

COMMIT;
