#!/bin/bash
# 1Panel快速启动脚本 - 开发模式

set -e

echo "=== 1Panel Pro版本快速启动 ==="

# 检查是否为root
if [ "$EUID" -eq 0 ]; then
    echo "⚠️  检测到root权限，将创建完整配置"
    USE_SUDO=""
else
    echo "ℹ️  非root用户，将使用sudo创建配置"
    USE_SUDO="sudo"
fi

# 创建必要的目录
echo "1. 创建配置目录..."
$USE_SUDO mkdir -p /opt/1panel/{conf,db,backup,uploads,downloads,ssl,logs}
$USE_SUDO mkdir -p /opt/1panel/resource/{apps,modules}

# 创建开发配置文件
echo "2. 创建配置文件..."
$USE_SUDO tee /opt/1panel/conf/app.yaml > /dev/null <<'EOF'
base:
  mode: dev
  username: admin
  password: 1panel123
  language: zh
  is_demo: false
  is_intl: false
  is_offline: false
  is_fxplay: false
  version: v2.0.0-dev
  install_dir: /opt/1panel
  change_user_info: ""
  encrypt_key: 1panel_encrypt_key_default

conn:
  port: "9999"
  bindAddress: 0.0.0.0
  ipv6: disable
  ssl: disable
  entrance: entrance

remote_url:
  repo_url: https://resource.1panel.hk
  resource_url: https://resource.1panel.hk

log:
  level: info
  timeZone: Asia/Shanghai
  log_name: 1panel
  log_suffix: log
  max_backup: 10
EOF

# 设置权限
echo "3. 设置权限..."
$USE_SUDO chown -R $USER:$USER /opt/1panel 2>/dev/null || true
$USE_SUDO chmod -R 755 /opt/1panel

# 创建数据库目录
echo "4. 初始化数据库目录..."
touch /opt/1panel/db/.gitkeep

echo ""
echo "✅ 配置创建完成！"
echo ""
echo "📁 配置文件: /opt/1panel/conf/app.yaml"
echo "📁 数据目录: /opt/1panel/"
echo ""
echo "🚀 启动命令:"
echo "   Agent: cd agent && ./1panel-agent"
echo "   Core:  cd core && ./1panel-core"
echo ""
echo "🌐 访问地址: http://localhost:9999/entrance"
echo "👤 用户名: admin"
echo "🔑 密码: 1panel123"
echo ""