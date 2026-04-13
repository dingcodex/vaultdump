# MySQL 备份脚本部署与配置指南

本文档说明将备份方案部署到生产环境（如 `/root/mysqldump`）的完整步骤，包括文件授权、ossutil 安装与配置等。

---

## 1. 目录与文件部署

### 1.1 创建部署目录

```bash
sudo mkdir -p /root/mysqldump/{bin,conf,backup,logs}
```

### 1.2 复制文件

将以下文件复制到对应目录：

| 源文件 | 目标路径 |
|--------|----------|
| `bin/backup.sh` | `/root/mysqldump/bin/backup.sh` |
| `conf/backup.conf` | `/root/mysqldump/conf/backup.conf` |
| `conf/backcron` | `/root/mysqldump/conf/backcron` |

### 1.3 文件授权

```bash
# 备份脚本必须可执行
chmod 755 /root/mysqldump/bin/backup.sh

# 配置文件建议只读（防止误改）
chmod 644 /root/mysqldump/conf/backup.conf
chmod 644 /root/mysqldump/conf/backcron

# backup、logs 目录需可写（脚本会自动创建，此处为预创建）
chmod 755 /root/mysqldump/backup
chmod 755 /root/mysqldump/logs
```

**权限说明：**

| 路径 | 权限 | 说明 |
|------|------|------|
| `bin/backup.sh` | 755 (rwxr-xr-x) | 可执行脚本 |
| `conf/*.conf` | 644 (rw-r--r--) | 仅 root 可写，防止误改 |
| `backup/` | 755 | 备份文件输出目录 |
| `logs/` | 755 | 日志输出目录 |

---

## 2. ossutil 安装与配置

备份脚本依赖 ossutil 上传文件至阿里云 OSS。推荐使用 **ossutil 2.0**，也可使用 ossutil 1.x。

### 2.1 方式一：ossutil 2.0（推荐）

**环境：** Alibaba Cloud Linux 3 / CentOS

```bash
# 1. 安装 unzip（若未安装）
sudo yum install -y unzip

# 2. 下载（按架构选择，以下为 x86_64）
curl -o /tmp/ossutil.zip https://gosspublic.alicdn.com/ossutil/v2/2.2.1/ossutil-2.2.1-linux-amd64.zip

# 3. 解压并安装
cd /tmp
unzip ossutil.zip
cd ossutil-2.2.1-linux-amd64
chmod 755 ossutil
sudo mv ossutil /usr/local/bin/
sudo ln -sf /usr/local/bin/ossutil /usr/bin/ossutil

# 4. 验证
ossutil
```

**架构对照：**

| 系统 | 架构 | 下载链接 |
|------|------|----------|
| Linux | x86_64 | `ossutil-2.2.1-linux-amd64.zip` |
| Linux | ARM64 | `ossutil-2.2.1-linux-arm64.zip` |
| Linux | x86_32 | `ossutil-2.2.1-linux-386.zip` |
| Linux | ARM32 | `ossutil-2.2.1-linux-arm.zip` |

### 2.2 方式二：ossutil 1.x 一键安装

```bash
# 需先安装 unzip
sudo yum install -y unzip   # Alibaba Cloud Linux / CentOS
# 或
sudo apt install -y unzip   # Ubuntu / Debian

# 一键安装
sudo -v ; curl https://gosspublic.alicdn.com/ossutil/install.sh | sudo bash

# 验证
ossutil
```

安装完成后，ossutil 位于 `/usr/bin/`。

### 2.3 配置 ossutil（AccessKey）

执行配置命令：

```bash
ossutil config
```

按提示输入（使用 root 执行时，配置文件一般为 `/root/.ossutilconfig`）：

| 参数 | 说明 | 示例 |
|------|------|------|
| 配置文件路径 | 回车使用默认 | `/root/.ossutilconfig` |
| Endpoint | Bucket 所在地域 | `https://oss-cn-hangzhou.aliyuncs.com` |
| AccessKey ID | 阿里云 AccessKey | 在 RAM 控制台创建 |
| AccessKey Secret | 对应 Secret | 创建时保存 |
| 语言 | CH/EN | `CH` |
补充：
region：cn-shanghai
endpoint: 直接回车使用默认

**内网访问**（ECS 与 OSS 同地域）：

- Endpoint 示例：`https://oss-cn-hangzhou-internal.aliyuncs.com`

**AccessKey 获取：**

- [RAM 控制台创建 AccessKey](https://ram.console.aliyun.com/manage/ak)
- 建议为备份创建专用 RAM 用户，仅授予 OSS 读写权限

### 2.4 验证 OSS 连通性

```bash
# 列出指定 bucket 内容（将 your-bucket-name 替换为实际 bucket）
ossutil ls oss://your-bucket-name/
```

---

## 3. MySQL 认证配置

密码必须存放在 `~/.my.cnf`，禁止写在脚本中。

```bash
# 创建/编辑 root 用户的配置文件
sudo tee /root/.my.cnf << 'EOF'
[client]
user=root
password=你的MySQL密码
EOF

# 限制仅 root 可读
chmod 600 /root/.my.cnf
```

**说明：** `chmod 600` 确保其他用户无法读取密码。

---

## 4. 备份配置文件

编辑 `/root/mysqldump/conf/backup.conf`：

```bash
sudo vim /root/mysqldump/conf/backup.conf
```

**必改项：**

```bash
# 将 your-bucket-name 改为实际 OSS Bucket 名称
OSS_BUCKET="your-bucket-name"
```

**可选项：**

| 配置项 | 默认值 | 说明 |
|--------|--------|------|
| `OSS_BUCKET` | your-bucket-name | OSS Bucket 名称（必填） |
| `OSS_PREFIX` | mysql-backup | OSS 对象前缀 |
| `RETENTION_DAYS` | 7 | 本地备份保留天数 |
| `DATABASES` | account activiti hire hire_config project workflow | 备份库列表 |

---

## 5. 定时任务配置（可选）

全量备份建议每日凌晨 3 点执行：

```bash
crontab -e
```

添加：

```
0 3 * * * /bin/bash /root/mysqldump/bin/backup.sh >> /root/mysqldump/logs/cron.log 2>&1
```

或使用已提供的配置：

```bash
crontab /root/mysqldump/conf/backcron
```

---

## 6. 部署校验

```bash
# 1. 检查脚本可执行
ls -la /root/mysqldump/bin/backup.sh
# 应显示 -rwxr-xr-x

# 2. 检查 MySQL 配置
mysql -e "SELECT 1"
# 应能无密码登录

# 3. 检查 ossutil
ossutil ls oss://你的bucket名称/
# 应能列出 bucket 内容

# 4. 手动执行单库备份测试
/root/mysqldump/bin/backup.sh single hire
# 检查 /root/mysqldump/logs/backup.log 和 OSS 中是否出现备份文件
```

---

## 7. 常见问题

### ossutil 命令不存在

- 检查 PATH：`which ossutil`、`ls /usr/bin/ossutil /usr/local/bin/ossutil`
- 若为手动安装，确保 `ossutil` 在 PATH 中或已建立 `/usr/bin/ossutil` 软链接

### 上传 OSS 失败

- 执行 `ossutil config` 确认 AccessKey 正确
- 检查 Bucket 权限、地域是否匹配
- 内网 ECS 建议使用内网 Endpoint

### MySQL 连接失败

- 确认 `~/.my.cnf` 存在且权限为 600
- 测试：`mysql --defaults-file=~/.my.cnf -e "SELECT 1"`

### 脚本无执行权限

```bash
chmod 755 /root/mysqldump/bin/backup.sh
```

---

## 8. 参考链接

- [ossutil 安装与配置（阿里云官方）](https://help.aliyun.com/zh/oss/developer-reference/install-ossutil)
- [ossutil 2.0 安装指南](https://help.aliyun.com/zh/oss/install-ossutil2)
- [地域与 Endpoint 对照表](https://help.aliyun.com/zh/oss/user-guide/regions-and-endpoints)
