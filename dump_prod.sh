#!/bin/bash

# 检查输入参数数量
if [ "$#" -lt 2 ]; then
    echo "Usage: $0 <backup|restore> <db_name> [backup_file]"
    echo "示例 (备份): $0 backup my_database"
    echo "示例 (恢复): $0 restore my_database /path/to/backup.sql"
    exit 1
fi

# 获取操作类型和数据库名称
operation=$1
db_name=$2
backup_file=$3

# MySQL 用户名和密码 (请根据实际情况修改)
MYSQL_USER="root"
MYSQL_PASSWORD="p^cpS8Tq5veF"

# 获取当前日期，格式为YYYYMMDD
current_date=$(date +%Y%m%d)

# 备份数据库的函数
backup_database() {
    # 检查备份目录是否存在，不存在则创建
    backup_dir="/root/mysqldump"
    mkdir -p $backup_dir

    # 构建备份文件路径
    backup_path="${backup_dir}/${db_name}/${db_name}_${current_date}.sql"

    # 执行 mysqldump 备份
    mysqldump -u$MYSQL_USER -p$MYSQL_PASSWORD $db_name > $backup_path

    if [ $? -eq 0 ]; then
        echo "备份成功，文件保存为 $backup_path"
    else
        echo "备份失败"
        exit 1
    fi
}

# 恢复数据库的函数
restore_database() {
    if [ -z "$backup_file" ]; then
        echo "请提供备份文件路径用于恢复"
        exit 1
    fi

    if [ ! -f "$backup_file" ]; then
        echo "备份文件 $backup_file 不存在"
        exit 1
    fi

    # 确认是否继续
    read -p "确认要将 $backup_file 恢复到数据库 $db_name? (y/n): " confirm
    if [ "$confirm" != "y" ]; then
        echo "恢复操作已取消"
        exit 0
    fi

    # 恢复数据库
    mysql -u$MYSQL_USER -p$MYSQL_PASSWORD -e "DROP DATABASE IF EXISTS $db_name; CREATE DATABASE $db_name;"
    mysql -u$MYSQL_USER -p$MYSQL_PASSWORD $db_name < $backup_file

    if [ $? -eq 0 ]; then
        echo "数据库 $db_name 恢复成功"
    else
        echo "恢复失败"
        exit 1
    fi
}

# 根据操作选择执行备份或恢复
case $operation in
    backup)
        backup_database
        ;;
    restore)
        restore_database
        ;;
    *)
        echo "无效的操作类型: $operation (请使用 backup 或 restore)"
        exit 1
        ;;
esac
