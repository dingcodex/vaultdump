#!/bin/bash

# 检查是否提供了db名称作为参数
if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <db_name> 请指定数据库名称"
    exit 1
fi

# 从命令行参数获取db名称
db_name=$1

# 获取当前日期，格式为YYYYMMDD
current_date=$(date +%Y%m%d)

# 构建mysqldump命令
mysqldump_command="mysqldump -uroot -pp^cpS8Tq5veF $db_name > /root/mysqldump/${db_name}/${db_name}_${current_date}.sql"

# 执行命令
eval $mysqldump_command

# 输出完成信息
echo "mysqldump for $db_name completed, file saved as ${db_name}_${current_date}.sql"