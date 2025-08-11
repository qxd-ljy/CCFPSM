#!/bin/bash

# Claude 代理商管理器 Web 版本启动脚本

echo "🤖 Claude 代理商管理器 Web 版本"
echo "=================================="

# 检查 Node.js
if ! command -v node &> /dev/null; then
    echo "❌ 错误: 需要 Node.js"
    echo "📥 请先安装 Node.js: https://nodejs.org/"
    exit 1
fi

echo "✅ 检测到 Node.js: $(node --version)"

# 进入前端目录
cd frontend

# 检查是否已安装依赖
if [ ! -d "node_modules" ]; then
    echo "📦 正在安装依赖..."
    npm install
    
    if [ $? -eq 0 ]; then
        echo "✅ 依赖安装成功"
    else
        echo "❌ 依赖安装失败"
        exit 1
    fi
else
    echo "✅ 依赖已安装"
fi

echo ""
echo "🚀 启动开发服务器..."
echo "🌐 访问地址: http://localhost:5000"
echo "⏹️  按 Ctrl+C 停止服务"
echo ""

# 启动开发服务器
npm run dev
