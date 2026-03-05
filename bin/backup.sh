#!/bin/bash
#
# MySQL 备份统一入口脚本
# 1. 全量备份：backup.sh [full]     - 备份所有配置库并同步 OSS
# 2. 单库备份：backup.sh single <db> - 手动备份指定库并同步 OSS
#
# 依赖：~/.my.cnf (MySQL 认证)、ossutil (OSS 上传)
# 规范：AGENTS.md
#

set -euo pipefail

# 解析脚本所在路径，推导 BASE_DIR
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONF_FILE="${BASE_DIR}/conf/backup.conf"

# 加载配置
if [ ! -f "$CONF_FILE" ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: 配置文件不存在 $CONF_FILE" >&2
    exit 1
fi
# shellcheck source=/dev/null
source "$CONF_FILE"

# 覆盖 BASE_DIR（若 conf 中未设置）
export BASE_DIR
BACKUP_DIR="${BACKUP_DIR:-${BASE_DIR}/backup}"
LOG_FILE="${LOG_FILE:-${BASE_DIR}/logs/backup.log}"
LOG_DIR="$(dirname "$LOG_FILE")"
RETENTION_DAYS="${RETENTION_DAYS:-7}"
OSS_BUCKET="${OSS_BUCKET:-}"
OSS_PREFIX="${OSS_PREFIX:-mysql-backup}"

# 确保目录存在
mkdir -p "$BACKUP_DIR" "$LOG_DIR"

# 日志函数
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"; }
log_err() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR $*" | tee -a "$LOG_FILE" >&2; }

# 检查前置条件
check_prereq() {
    if [ ! -f ~/.my.cnf ]; then
        log_err "~/.my.cnf 不存在，请配置 MySQL 认证"
        exit 1
    fi
    if ! command -v mysqldump &>/dev/null; then
        log_err "mysqldump 未找到"
        exit 1
    fi
    if ! command -v ossutil &>/dev/null; then
        log_err "ossutil 未找到，请安装并配置"
        exit 1
    fi
    if [ -z "$OSS_BUCKET" ] || [ "$OSS_BUCKET" = "your-bucket-name" ]; then
        log_err "请在 conf/backup.conf 中设置 OSS_BUCKET"
        exit 1
    fi
}

# 执行单库备份
do_backup_db() {
    local db="$1"
    local ts
    ts=$(date +%Y%m%d_%H%M%S)
    local fname="${db}_${ts}.sql.gz"
    local outpath="${BACKUP_DIR}/${fname}"

    log "START backup $db"
    if mysqldump --defaults-file=~/.my.cnf --single-transaction --routines --triggers --events \
        "$db" 2>>"$LOG_FILE" | gzip -c > "$outpath"; then
        local size
        size=$(du -h "$outpath" | cut -f1)
        log "SUCCESS $db size=${size}"
    else
        log_err "FAILED $db"
        rm -f "$outpath"
        return 1
    fi

    # 上传 OSS
    local year month
    year=$(date +%Y)
    month=$(date +%m)
    local oss_path="oss://${OSS_BUCKET}/${OSS_PREFIX}/${db}/${year}/${month}/"
    if ossutil cp "$outpath" "${oss_path}${fname}" -f; then
        log "OSS uploaded ${db} -> ${oss_path}${fname}"
    else
        log_err "OSS upload failed ${db}"
        return 1
    fi
    return 0
}

# 清理过期本地备份
cleanup_old() {
    log "清理 ${RETENTION_DAYS} 天前的本地备份"
    find "$BACKUP_DIR" -name "*.sql.gz" -mtime +${RETENTION_DAYS} -type f 2>/dev/null | while read -r f; do
        if [ -f "$f" ]; then
            rm -f "$f" && log "删除 $f"
        fi
    done
}

# 全量备份
do_full_backup() {
    log "========== 全量备份开始 =========="
    local failed=0
    for db in $DATABASES; do
        if ! do_backup_db "$db"; then
            ((failed++)) || true
        fi
    done
    cleanup_old
    log "========== 全量备份结束 (失败: ${failed}) =========="
    [ "$failed" -eq 0 ]
}

# 单库备份
do_single_backup() {
    local db="$1"
    # 校验库名在白名单内
    local ok=0
    for d in $DATABASES; do
        if [ "$d" = "$db" ]; then ok=1; break; fi
    done
    if [ "$ok" -eq 0 ]; then
        log_err "数据库不在白名单: $db (允许: $DATABASES)"
        exit 1
    fi
    log "========== 单库备份开始: $db =========="
    do_backup_db "$db" || exit 1
    cleanup_old
    log "========== 单库备份结束 =========="
}

# 主入口
main() {
    check_prereq
    local mode="${1:-full}"
    local db="${2:-}"

    case "$mode" in
        full|"")
            do_full_backup
            ;;
        single)
            if [ -z "$db" ]; then
                log_err "用法: $0 single <db_name>"
                echo "用法: $0 [full|single <db_name>]"
                echo "  full       - 全量备份所有库并同步 OSS"
                echo "  single db  - 手动备份指定库并同步 OSS"
                echo "  白名单库: $DATABASES"
                exit 1
            fi
            do_single_backup "$db"
            ;;
        *)
            log_err "未知模式: $mode"
            echo "用法: $0 [full|single <db_name>]"
            exit 1
            ;;
    esac
}

main "$@"
