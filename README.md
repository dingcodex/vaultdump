# MySQL 数据库备份

基于 AGENTS.md 规范的 MySQL 备份方案，支持全量备份与手动单库备份，并同步至阿里云 OSS。

## 目录结构

```
mysqldump/
├── bin/
│   ├── backup.sh      # 备份入口
│   └── restore.sh     # 指定库恢复
├── conf/
│   ├── backup.conf    # 备份配置
│   └── backcron       # Crontab 示例
├── backup/            # 本地备份文件（自动创建）
└── logs/              # 日志目录（自动创建）
```

## 使用方式

### 1. 全量备份并同步 OSS

备份所有配置库（account, activiti, hire, hire_config, project, workflow）并上传至 OSS：

```bash
# 部署到 /root/mysqldump 后执行
/root/mysqldump/bin/backup.sh
# 或显式指定
/root/mysqldump/bin/backup.sh full
```

### 2. 手动单库备份并同步 OSS

只备份指定数据库并上传 OSS：

```bash
/root/mysqldump/bin/backup.sh single hire
/root/mysqldump/bin/backup.sh single account
```

### 3. 指定库恢复

从本地备份文件恢复指定数据库（**仅在测试实例执行**）：

```bash
# 用法: restore.sh <数据库名> <备份文件路径>
./bin/restore.sh hire /root/mysqldump/backup/hire_20260306_100000.sql.gz
./bin/restore.sh project /path/to/project_20260306_120000.sql.gz
```

- 支持 `.sql.gz` 和 `.sql`；执行前会确认，会先 DROP 再 CREATE 该库后导入
- ~/.my.cnf 中的用户需具备 DROP/CREATE DATABASE 及导入权限

## 部署前准备

详细部署步骤见 **[部署配置文档](docs/DEPLOY.md)**，包括：

- 目录创建与文件授权
- ossutil 安装与配置
- MySQL 认证、定时任务等

**简要清单：**

1. **MySQL 认证**：在 `~/.my.cnf` 配置（禁止在脚本中写密码）
2. **OSS**：安装并配置 ossutil（`ossutil config` 配置 AccessKey）
3. **配置文件**：在 `conf/backup.conf` 中设置 `OSS_BUCKET`

4. **定时任务**（可选）：

   ```bash
   crontab -e
   # 添加: 0 3 * * * /bin/bash /root/mysqldump/bin/backup.sh >> /root/mysqldump/logs/cron.log 2>&1
   ```

## 备份规范

- 使用 `--single-transaction`，禁止锁表
- gzip 压缩，命名：`数据库名_YYYYMMDD_HHMMSS.sql.gz`
- OSS 路径：`oss://bucket/mysql-backup/{database}/YYYY/MM/`
- 本地保留 7 天，超期自动清理
