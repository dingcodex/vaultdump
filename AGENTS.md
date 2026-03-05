MySQL Backup Engineering Specification
Location: /root/mysqldump
Environment: Alibaba Cloud Linux 3 + MySQL 8.0

1. 目标 (Objective)

本目录用于管理 MySQL 数据库自动备份任务，要求：

自动定时执行

支持上传至 OSS

支持失败日志记录

支持自动清理历史备份

具备可恢复性验证能力

结构清晰，便于扩展

2. 当前数据库列表
数据库
account
activiti
hire
hire_config
project
workflow
3. 目录结构规范
/bin/backup.sh
/conf/backup.conf
/conf/backcron
/logs/backup.log

禁止：

在脚本中写死密码

将日志和备份文件混放

每个数据库一个独立脚本（必须统一入口）

4. 备份策略设计原则
4.1 备份方式

默认使用：

小于 20GB：mysqldump

大于 20GB：Percona XtraBackup

当前采用：mysqldump

4.2 备份要求

使用 --single-transaction

禁止锁表

启用 gzip 压缩

每个数据库单独文件

文件命名规则：

数据库名_YYYYMMDD_HHMMSS.sql.gz
5. 日志规范

所有备份输出必须：

输出到 logs/backup.log

记录开始时间

记录结束时间

记录文件大小

记录上传结果

记录错误信息

示例格式：

[2026-03-03 03:00:01] START backup hire
[2026-03-03 03:00:15] SUCCESS hire size=152MB
6. OSS 上传规范

使用 ossutil

上传路径规范：

oss://bucket-name/mysql-backup/{database}/YYYY/MM/

必须检查上传结果

上传失败立即退出并记录日志

7. 本地清理策略

保留最近 7 天本地备份

删除超过 7 天文件

删除前必须确认文件存在

8. 安全规范

MySQL 密码必须存储在 ~/.my.cnf

禁止在脚本中出现明文密码

OSS AccessKey 不得写入脚本

日志中不得输出密码

9. 定时任务规范

统一使用 root crontab：

0 3 * * * /bin/bash /root/mysqldump/bin/backup.sh >> /root/mysqldump/logs/cron.log 2>&1

禁止：

多个 cron 同时备份

随机时间执行

10. 恢复测试规范

每季度必须执行：

随机选取一个数据库

下载备份

恢复到测试实例

验证可用性

备份 ≠ 可恢复

11. 优化方向（未来升级）

增加增量备份

增加 binlog 归档

增加企业级监控告警

支持备份状态邮件通知

12. 禁止事项

❌ 禁止手动删除备份
❌ 禁止直接修改 backup.sh
❌ 禁止绕过统一入口脚本
❌ 禁止在生产环境测试恢复

13. 版本记录
v1.0 - 初始化备份规范
Author: 运维负责人
Date: 2026-03-03