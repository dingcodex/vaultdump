#!/bin/bash
#
# MySQL 单库恢复脚本
# 用法: restore.sh <数据库名> <备份文件路径>
# 示例: restore.sh hire /root/mysqldump/backup/hire_20260306_100000.sql.gz
#
# 依赖: ~/.my.cnf（需具备 DROP/CREATE DATABASE 及导入权限）
# 注意: 禁止在生产库直接恢复，请在测试实例操作
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONF_FILE="${BASE_DIR}/conf/backup.conf"

[ -f "$CONF_FILE" ] && source "$CONF_FILE"
export BASE_DIR
LOG_FILE="${LOG_FILE:-${BASE_DIR}/logs/backup.log}"
LOG_DIR="$(dirname "$LOG_FILE")"
BACKUP_DIR="${BACKUP_DIR:-${BASE_DIR}/backup}"
DATABASES="${DATABASES:-account project workflow activiti hire_config hire}"

mkdir -p "$LOG_DIR"

log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"; }
log_err() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR $*" | tee -a "$LOG_FILE" >&2; }

usage() {
    echo "用法: $0 <数据库名> <备份文件路径>"
    echo ""
    echo "示例:"
    echo "  $0 hire ${BACKUP_DIR}/hire_20260306_100000.sql.gz"
    echo "  $0 project /path/to/project_20260306_120000.sql.gz"
    echo ""
    echo "允许恢复的数据库: $DATABASES"
    exit 1
}

# 参数
db="${1:-}"
backup_file="${2:-}"

if [ -z "$db" ] || [ -z "$backup_file" ]; then
    usage
fi

# 白名单校验
ok=0
for d in $DATABASES; do
    if [ "$d" = "$db" ]; then ok=1; break; fi
done
if [ "$ok" -eq 0 ]; then
    log_err "数据库不在白名单: $db (允许: $DATABASES)"
    exit 1
fi

if [ ! -f "$backup_file" ]; then
    log_err "备份文件不存在: $backup_file"
    exit 1
fi

if [ ! -f ~/.my.cnf ]; then
    log_err "~/.my.cnf 不存在，请配置 MySQL 认证"
    exit 1
fi

# 确认
echo "即将恢复数据库: $db"
echo "备份文件: $backup_file"
echo "操作将执行: DROP DATABASE IF EXISTS \`$db\`; CREATE DATABASE \`$db\`; 然后导入备份"
read -p "确认继续? (y/N): " confirm
if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
    echo "已取消"
    exit 0
fi

log "========== 开始恢复: $db 来自 $backup_file =========="

# 建库
mysql --defaults-file=~/.my.cnf -e "DROP DATABASE IF EXISTS \`$db\`; CREATE DATABASE \`$db\`;"
if [ $? -ne 0 ]; then
    log_err "建库失败"
    exit 1
fi

# 导入
if [[ "$backup_file" == *.gz ]]; then
    gunzip -c "$backup_file" | mysql --defaults-file=~/.my.cnf "$db"
else
    mysql --defaults-file=~/.my.cnf "$db" < "$backup_file"
fi

if [ $? -eq 0 ]; then
    log "SUCCESS 恢复完成: $db"
else
    log_err "FAILED 导入失败: $db"
    exit 1
fi

log "========== 恢复结束 =========="
echo "恢复完成: $db"
