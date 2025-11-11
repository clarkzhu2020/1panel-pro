#!/bin/bash
# 1Panel 前端快速启动脚本

set -e

echo "=== 1Panel 前端开发环境启动 ==="

cd "$(dirname "$0")/frontend"

# 检查 node_modules
if [ ! -d "node_modules" ]; then
    echo "📦 安装依赖包..."
    npm install
else
    echo "✅ 依赖包已安装"
fi

echo ""
echo "🚀 启动Vite开发服务器..."
echo ""
echo "📝 访问地址："
echo "   前端开发: http://localhost:5173"
echo "   后端API:  http://localhost:9999"
echo ""
echo "💡 提示："
echo "   - Vite会自动代理API请求到后端"
echo "   - 修改代码会自动热重载"
echo "   - 按Ctrl+C停止服务"
echo ""

npm run dev
