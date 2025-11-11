# 1Panel Pro功能测试指南

## 前置要求

### 系统环境
- 操作系统: Linux (Ubuntu/Debian/CentOS等)
- Go版本: 1.21+
- Node.js版本: 16+
- Docker: 已安装并运行

### 依赖安装
```bash
# ClamAV病毒扫描（必需）
# Ubuntu/Debian
sudo apt-get update
sudo apt-get install clamav clamav-daemon

# CentOS/RHEL
sudo yum install clamav clamd

# 更新病毒库
sudo freshclam
```

## 编译和运行

### 1. 编译前端
```bash
cd frontend
npm install
npm run build:pro  # 或 npm run dev
```

### 2. 编译后端
```bash
# Agent层
cd agent
go build -o 1panel-agent cmd/server/main.go

# Core层  
cd ../core
go build -o 1panel-core cmd/server/main.go
```

### 3. 启动服务
```bash
# 启动Agent
cd agent
./1panel-agent

# 启动Core（另一个终端）
cd core
./1panel-core
```

## 功能测试

### 测试1: ClamAV病毒扫描

#### 步骤1: 创建测试病毒文件
```bash
# EICAR测试文件（无害的测试病毒特征码）
echo 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' > /tmp/eicar.com

# 创建测试目录结构
mkdir -p /tmp/virus-test/{clean,infected}
echo "This is a clean file" > /tmp/virus-test/clean/normal.txt
echo 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' > /tmp/virus-test/infected/virus.txt
```

#### 步骤2: 在Web界面配置扫描任务
1. 登录1Panel管理界面
2. 导航到: **工具箱** -> **病毒扫描**
3. 点击 **添加定时扫描任务**
4. 配置扫描参数:
   - 任务名称: `测试扫描`
   - 扫描路径: `/tmp/virus-test`
   - 执行周期: `*/5 * * * *` (每5分钟)
   - 超时时间: `300` (秒)
   - 处理策略: `copy` (复制到隔离目录)
   - 隔离目录: `/tmp/quarantine`

#### 步骤3: 手动触发扫描
```bash
# 查看Cron任务是否创建
curl -H "Authorization: Bearer YOUR_TOKEN" \
  http://localhost:9999/api/v1/toolbox/clam/list

# 手动执行扫描（如果不想等待Cron）
clamscan -r /tmp/virus-test
```

#### 步骤4: 检查扫描结果
```bash
# 查看扫描记录
curl -H "Authorization: Bearer YOUR_TOKEN" \
  http://localhost:9999/api/v1/toolbox/clam/records

# 检查数据库
sqlite3 /opt/1panel/db/1Panel.db "SELECT * FROM clam_records ORDER BY start_time DESC LIMIT 1;"

# 验证隔离文件
ls -la /tmp/quarantine/1panel-infected/测试扫描/
```

#### 预期结果
- 扫描记录中显示发现1个感染文件: `virus.txt`
- 感染文件已被复制到 `/tmp/quarantine/1panel-infected/测试扫描/`
- 日志显示: `Found 1 infected files`

---

### 测试2: 自定义应用商店

#### 步骤1: 配置私有Docker Registry（可选）
```bash
# 使用Docker Registry 2.0
docker run -d -p 5000:5000 --name registry registry:2

# 推送测试镜像
docker pull nginx:alpine
docker tag nginx:alpine localhost:5000/1panel/nginx:alpine
docker push localhost:5000/1panel/nginx:alpine
```

#### 步骤2: 在Web界面配置
1. 导航到: **面板设置** -> **应用商店**
2. 启用 **使用自定义应用商店**
3. 设置 **镜像前缀**: `localhost:5000/1panel/`
4. 保存设置

#### 步骤3: 验证配置
```bash
# 查询设置
curl -H "Authorization: Bearer YOUR_TOKEN" \
  http://localhost:9999/api/v1/settings/search

# 检查数据库
sqlite3 /opt/1panel/db/1Panel.db \
  "SELECT key, value FROM settings WHERE key IN ('UseCustomAppStore', 'CustomAppStoreImagePrefix');"
```

#### 步骤4: 测试应用安装
1. 导航到: **应用商店**
2. 选择任意应用（如Nginx）
3. 点击安装
4. 检查Docker拉取日志

#### 预期结果
```bash
# Docker日志应显示从自定义仓库拉取
docker logs $(docker ps -l -q) | grep "localhost:5000/1panel"
```

---

### 测试3: SMS告警日志

#### 步骤1: 创建告警规则
1. 导航到: **面板设置** -> **告警管理**
2. 添加告警规则:
   - 类型: `系统监控`
   - 项目: `CPU使用率`
   - 阈值: `80%`
   - 周期: `5分钟`
   - 方法: `SMS`

#### 步骤2: 模拟告警触发
```bash
# 创建告警日志（使用API）
curl -X POST http://localhost:9999/api/v1/alert/test \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "type": "system",
    "alertId": 1,
    "status": "pending",
    "alertDetail": "CPU使用率: 85%",
    "alertRule": "CPU > 80%",
    "count": 1,
    "message": "系统CPU使用率超过阈值",
    "method": "sms"
  }'
```

#### 步骤3: 查看告警日志
```bash
# API查询
curl -H "Authorization: Bearer YOUR_TOKEN" \
  http://localhost:9999/api/v1/alert/logs?method=sms

# 数据库查询
sqlite3 /opt/1panel/db/1Panel.db \
  "SELECT * FROM alert_logs WHERE method='sms' ORDER BY created_at DESC LIMIT 5;"
```

#### 预期结果
- 告警日志表中新增SMS方法的记录
- 日志显示: `Created SMS alert log: type=system, method=sms`
- Web界面可查看告警历史

---

### 测试4: SSL证书推送（多节点）

#### 注意
此功能需要完整的多节点管理模块，当前实现为框架版本。

#### 步骤1: 配置节点（模拟）
```bash
# 在数据库中添加测试节点
sqlite3 /opt/1panel/db/1Panel.db <<EOF
INSERT INTO nodes (name, address, port, status, token, created_at, updated_at) 
VALUES ('node1', '192.168.1.100', 9998, 'active', 'test-token-123', datetime('now'), datetime('now'));
EOF
```

#### 步骤2: 创建SSL证书
1. 导航到: **网站** -> **证书管理**
2. 申请或上传SSL证书
3. 编辑证书，启用 **推送到节点**
4. 选择目标节点: `node1`

#### 步骤3: 检查日志
```bash
# 查看推送日志
grep "Pushing SSL certificate" /opt/1panel/logs/1panel.log

# 预期输出
# [INFO] Pushing SSL certificate to nodes: domain=example.com, nodes=[1]
# [INFO] SSL certificate push to nodes: [1] (multi-node feature requires complete node management module)
```

#### 当前状态
- ⚠️ 证书推送功能为框架实现
- 日志会记录推送操作但不会实际传输文件
- 需要实现完整的节点管理和文件传输模块

---

## 调试技巧

### 查看实时日志
```bash
# Agent日志
tail -f /opt/1panel/logs/agent.log

# Core日志
tail -f /opt/1panel/logs/core.log

# 过滤特定功能
grep "ClamAV\|SMS\|SSL" /opt/1panel/logs/*.log
```

### 数据库检查
```bash
# 连接数据库
sqlite3 /opt/1panel/db/1Panel.db

# 常用查询
.schema clam_records        # 扫描记录表结构
.schema alert_logs          # 告警日志表结构
.schema settings            # 设置表结构

# 清理测试数据
DELETE FROM clam_records WHERE created_at < datetime('now', '-1 day');
DELETE FROM alert_logs WHERE created_at < datetime('now', '-1 day');
```

### 性能监控
```bash
# 检查Cron任务
ps aux | grep 1panel

# 查看资源使用
top -p $(pgrep -f 1panel)

# ClamAV进程监控
ps aux | grep clamscan
```

## 常见问题

### Q1: ClamAV扫描不工作
```bash
# 检查ClamAV安装
clamscan --version

# 更新病毒库
sudo freshclam

# 检查权限
sudo chmod +x /usr/bin/clamscan
```

### Q2: 告警日志不创建
```bash
# 检查数据库表
sqlite3 /opt/1panel/db/1Panel.db ".tables" | grep alert

# 检查表结构
sqlite3 /opt/1panel/db/1Panel.db ".schema alert_logs"

# 测试数据库写入
sqlite3 /opt/1panel/db/1Panel.db \
  "INSERT INTO alert_logs (type, status, alert_id, alert_detail, alert_rule, count, message, method, created_at, updated_at) 
   VALUES ('test', 'pending', 0, 'test', 'test', 1, 'test', 'sms', datetime('now'), datetime('now'));"
```

### Q3: 自定义应用商店不生效
```bash
# 验证设置
curl http://localhost:9999/api/v1/settings/search \
  -H "Authorization: Bearer YOUR_TOKEN" | jq '.data[] | select(.key | contains("Custom"))'

# 手动更新设置
sqlite3 /opt/1panel/db/1Panel.db \
  "UPDATE settings SET value='enable' WHERE key='UseCustomAppStore';"
```

### Q4: 编译错误
```bash
# 清理并重新编译
cd agent
go clean -cache
go mod tidy
go build -v -o 1panel-agent cmd/server/main.go

# 检查Go版本
go version  # 需要 >= 1.21
```

## 集成测试脚本

```bash
#!/bin/bash
# test-pro-features.sh

echo "=== 1Panel Pro功能测试 ==="

# 1. ClamAV测试
echo "1. 测试ClamAV扫描..."
mkdir -p /tmp/test-scan
echo 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' > /tmp/test-scan/virus.txt
clamscan /tmp/test-scan/virus.txt
if [ $? -eq 1 ]; then
    echo "✓ ClamAV检测到病毒文件"
else
    echo "✗ ClamAV未检测到病毒"
fi

# 2. 数据库测试
echo "2. 测试数据库连接..."
sqlite3 /opt/1panel/db/1Panel.db "SELECT COUNT(*) FROM settings;" > /dev/null 2>&1
if [ $? -eq 0 ]; then
    echo "✓ 数据库连接正常"
else
    echo "✗ 数据库连接失败"
fi

# 3. 设置测试
echo "3. 测试自定义应用商店设置..."
CUSTOM_STORE=$(sqlite3 /opt/1panel/db/1Panel.db "SELECT value FROM settings WHERE key='UseCustomAppStore';")
echo "  UseCustomAppStore: $CUSTOM_STORE"

# 4. 日志测试
echo "4. 检查日志文件..."
if [ -f /opt/1panel/logs/agent.log ]; then
    echo "✓ Agent日志存在"
    tail -n 5 /opt/1panel/logs/agent.log
else
    echo "✗ Agent日志不存在"
fi

echo "=== 测试完成 ==="
```

运行测试:
```bash
chmod +x test-pro-features.sh
./test-pro-features.sh
```

## 性能基准

### ClamAV扫描性能
- 小文件扫描 (<100MB): ~1-5秒
- 大目录扫描 (>1GB): 根据文件数量，约10-60秒
- 内存占用: ~200MB

### 数据库操作性能
- 单条记录插入: <10ms
- 批量查询 (100条): <50ms
- 索引扫描: <20ms

## 安全注意事项

1. **生产环境**: 当前实现仅用于学习，生产环境请使用官方Pro版本
2. **权限控制**: ClamAV需要适当的文件访问权限
3. **资源限制**: 病毒扫描可能消耗大量CPU/IO，建议在低峰期执行
4. **数据备份**: 测试前备份数据库和配置文件

---

**最后更新**: 2024
**测试环境**: Ubuntu 22.04 LTS, Go 1.21, Node.js 18
