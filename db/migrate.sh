#!/usr/bin/env bash
# ============================================================================
# AI Music Companion · 数据库迁移脚本
#
# 用法：
#   export DATABASE_URL="postgres://user:pass@127.0.0.1:5432/ai_music"
#   ./db/migrate.sh up           应用全部未执行的迁移（每个迁移单事务）
#   ./db/migrate.sh status       查看迁移状态
#   ./db/migrate.sh schema       由 migrations/*.sql 重新生成 schema.sql
#   ./db/migrate.sh seed         导入开发演示数据（db/seeds/dev_seed.sql）
#   ./db/migrate.sh verify       校验表、触发器与关键约束
#   ./db/migrate.sh reset --yes  清空 public schema 并重新迁移（仅开发环境）
#
# 说明：
#   - 未设置 DATABASE_URL 时，psql 使用标准 PG* 环境变量
#     （PGHOST / PGPORT / PGUSER / PGDATABASE / PGPASSWORD）。
#   - 可用 PSQL_BIN 指定 psql 可执行文件路径。
# ============================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MIG_DIR="$ROOT/migrations"
SEED_FILE="$ROOT/seeds/dev_seed.sql"
SCHEMA_FILE="$ROOT/schema.sql"
VERIFY_FILE="$ROOT/verify.sql"
PSQL_BIN="${PSQL_BIN:-psql}"

ensure_psql() {
  if ! command -v "$PSQL_BIN" >/dev/null 2>&1; then
    echo "错误：未找到 psql。请安装 PostgreSQL 客户端，或用 PSQL_BIN 指定路径。" >&2
    exit 127
  fi
}

run_psql() {
  if [ -n "${DATABASE_URL:-}" ]; then
    "$PSQL_BIN" "$DATABASE_URL" "$@"
  else
    "$PSQL_BIN" "$@"
  fi
}

ensure_migrations_table() {
  run_psql -v ON_ERROR_STOP=1 -q -c "
    CREATE TABLE IF NOT EXISTS schema_migrations (
      version    text PRIMARY KEY,
      name       text NOT NULL,
      applied_at timestamptz NOT NULL DEFAULT now()
    );"
}

list_migrations() {
  local f
  for f in "$MIG_DIR"/*.sql; do
    [ -e "$f" ] || continue
    printf '%s\n' "$f"
  done
}

cmd_up() {
  ensure_psql
  ensure_migrations_table
  local f version name applied
  while IFS= read -r f; do
    version="$(basename "$f" .sql)"
    name="$(basename "$f")"
    applied="$(run_psql -v ON_ERROR_STOP=1 -tAc \
      "SELECT 1 FROM schema_migrations WHERE version = '${version}'")"
    if [ "$applied" = "1" ]; then
      echo "  = ${version}（已应用）"
      continue
    fi
    echo "  + ${version}"
    run_psql -v ON_ERROR_STOP=1 --single-transaction \
      -f "$f" \
      -c "INSERT INTO schema_migrations (version, name) VALUES ('${version}', '${name}')"
  done < <(list_migrations)
  echo "迁移完成。"
}

cmd_status() {
  ensure_psql
  ensure_migrations_table
  local f version applied
  while IFS= read -r f; do
    version="$(basename "$f" .sql)"
    applied="$(run_psql -v ON_ERROR_STOP=1 -tAc \
      "SELECT 1 FROM schema_migrations WHERE version = '${version}'")"
    if [ "$applied" = "1" ]; then
      echo "  [x] ${version}"
    else
      echo "  [ ] ${version}（待应用）"
    fi
  done < <(list_migrations)
}

cmd_schema() {
  local f version name
  {
    echo "-- ============================================================================"
    echo "-- AI Music Companion · schema.sql"
    echo "-- 由 db/migrations/*.sql 自动汇总生成，请勿手工编辑。"
    echo "-- 重新生成：./db/migrate.sh schema"
    echo "-- 目标数据库：PostgreSQL 16+"
    echo "-- 用法：createdb ai_music && psql -d ai_music -v ON_ERROR_STOP=1 -f db/schema.sql"
    echo "-- ============================================================================"
    echo
    echo "BEGIN;"
    echo
    while IFS= read -r f; do
      echo "-- >>> $(basename "$f")"
      cat "$f"
      echo
    done < <(list_migrations)
    cat <<'SQL'
-- ---------------------------------------------------------------------------
-- 迁移记录（与 migrate.sh 保持一致；重复执行安全）
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS schema_migrations (
  version    text PRIMARY KEY,
  name       text NOT NULL,
  applied_at timestamptz NOT NULL DEFAULT now()
);
SQL
    while IFS= read -r f; do
      version="$(basename "$f" .sql)"
      name="$(basename "$f")"
      echo "INSERT INTO schema_migrations (version, name) VALUES ('${version}', '${name}') ON CONFLICT (version) DO NOTHING;"
    done < <(list_migrations)
    echo
    echo "COMMIT;"
  } > "$SCHEMA_FILE"
  echo "已生成 ${SCHEMA_FILE}"
}

cmd_seed() {
  ensure_psql
  if [ ! -f "$SEED_FILE" ]; then
    echo "错误：未找到 ${SEED_FILE}" >&2
    exit 1
  fi
  run_psql -v ON_ERROR_STOP=1 --single-transaction -f "$SEED_FILE"
  echo "演示数据已导入。"
}

cmd_verify() {
  ensure_psql
  run_psql -v ON_ERROR_STOP=1 -f "$VERIFY_FILE"
}

cmd_reset() {
  ensure_psql
  if [ "${1:-}" != "--yes" ] && [ "${AMC_ALLOW_RESET:-}" != "1" ]; then
    echo "reset 会清空 public schema 下的全部数据。确认请追加 --yes 或设置 AMC_ALLOW_RESET=1。" >&2
    exit 1
  fi
  echo "正在清空 public schema ..."
  run_psql -v ON_ERROR_STOP=1 -q -c "DROP SCHEMA IF EXISTS public CASCADE; CREATE SCHEMA public;"
  cmd_up
}

usage() {
  sed -n '2,20p' "$0"
}

case "${1:-}" in
  up)      cmd_up ;;
  status)  cmd_status ;;
  schema)  cmd_schema ;;
  seed)    cmd_seed ;;
  verify)  cmd_verify ;;
  reset)   shift; cmd_reset "${1:-}" ;;
  *)       usage; exit 1 ;;
esac
