# CCFPSM (Claude Code Full-Platform Supplier Management)

<div align="center">

![CCFPSM](https://img.shields.io/badge/CCFPSM-Claude%20Code%20Full--Platform%20Supplier%20Management-blue?style=for-the-badge&logo=anthropic)
![Version](https://img.shields.io/badge/version-1.0-green?style=for-the-badge)
![License](https://img.shields.io/badge/license-MIT-blue?style=for-the-badge)
![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20macOS%20%7C%20Windows-lightgrey?style=for-the-badge)

**一个现代化的 Claude API 供应商管理工具，提供直观的 Web 界面和完整的命令行支持**

</div>

## 🚀 功能特性

- **现代化 Web 界面**: 直观易用的图形化管理界面，支持可视化操作
- **多供应商管理**: 轻松添加、编辑、删除多个 Claude API 供应商
- **一键切换**: Web 界面快速切换当前使用的供应商
- **健康状态监测**: 实时检测所有供应商连接状态，批量健康检查
- **批量配置**: 支持批量导入供应商配置，提高配置效率
- **环境变量自动管理**: 自动处理 `ANTHROPIC_AUTH_TOKEN`、`ANTHROPIC_API_KEY`、`ANTHROPIC_BASE_URL`
- **命令行支持**: 同时提供完整的 CLI 工具支持
- **跨平台兼容**: Linux、macOS、Windows 全平台支持
- **简化同步机制**: 新终端自动加载，现有终端手动刷新

## 📦 安装指南

### 系统要求

- **操作系统**: Linux、macOS 或 Windows (Git Bash/WSL)
- **依赖**: `jq` (JSON 处理工具)
- **Shell**: bash、zsh 或兼容的 Shell

### Linux 系统安装

```bash
# 1. 安装依赖
# Ubuntu/Debian
sudo apt-get update && sudo apt-get install jq git

# CentOS/RHEL/Fedora
sudo yum install jq git  # 或 sudo dnf install jq git

# 2. 克隆项目
git clone https://github.com/qxd-ljy/CCFPSM.git
cd CCFPSM

# 3. 安装脚本
chmod +x CCFPSM.sh

# 4. 复制到系统路径 (推荐)
sudo cp CCFPSM.sh /usr/local/bin/claude-proxy

# 或复制到用户路径
mkdir -p ~/.local/bin
cp CCFPSM.sh ~/.local/bin/claude-proxy
chmod +x ~/.local/bin/claude-proxy
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

### macOS 系统安装

```bash
# 1. 安装依赖 (需要先安装 Homebrew)
brew install jq git

# 2. 克隆项目
git clone https://github.com/qxd-ljy/CCFPSM.git
cd CCFPSM

# 3. 安装脚本
chmod +x CCFPSM.sh

# 4. 复制到系统路径
sudo cp CCFPSM.sh /usr/local/bin/claude-proxy

# 或复制到用户路径
mkdir -p ~/.local/bin
cp CCFPSM.sh ~/.local/bin/claude-proxy
chmod +x ~/.local/bin/claude-proxy
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc  # macOS 默认使用 zsh
source ~/.zshrc
```

### Windows 系统安装

#### 方法1: 使用 Git Bash (推荐)

```bash
# 1. 安装 Git for Windows (包含 Git Bash)
# 下载：https://git-scm.com/download/win

# 2. 在 Git Bash 中安装 jq
# 下载 jq.exe: https://github.com/stedolan/jq/releases
# 将 jq.exe 放到 Git 安装目录的 usr/bin/ 文件夹中

# 3. 克隆项目
git clone https://github.com/qxd-ljy/CCFPSM.git
cd CCFPSM

# 4. 安装脚本
chmod +x CCFPSM.sh

# 5. 创建别名
mkdir -p ~/bin
cp CCFPSM.sh ~/bin/claude-proxy
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

#### 方法2: 使用 WSL (Windows Subsystem for Linux)

```bash
# 1. 启用 WSL 并安装 Ubuntu
# 参考: https://docs.microsoft.com/zh-cn/windows/wsl/install

# 2. 在 WSL 中按 Linux 系统安装方法操作
sudo apt-get update && sudo apt-get install jq git
git clone https://github.com/qxd-ljy/CCFPSM.git
cd CCFPSM
chmod +x CCFPSM.sh
sudo cp CCFPSM.sh /usr/local/bin/claude-proxy
```

## 🚀 快速开始

### Web 界面使用 (推荐)

#### Linux / macOS 启动

```bash
# 进入项目目录
cd CCFPSM

# 安装前端依赖
cd frontend && npm install && cd ..

# 安装后端依赖
cd backend && pip3 install -r requirements.txt && cd ..

# 启动后端服务 (新开一个终端)
cd backend && python3 main.py

# 启动前端服务 (新开另一个终端)
cd frontend && npm run dev
# 或者使用启动脚本
./start-web.sh

# 前端访问：http://localhost:5000
# 后端 API：http://localhost:3000
```

#### Windows 启动

```bash
# 在 Git Bash 或 WSL 中执行
cd CCFPSM

# 安装 Node.js 依赖 (需要先安装 Node.js)
cd frontend && npm install && cd ..

# 安装 Python 依赖 (需要先安装 Python 3)
cd backend && pip install -r requirements.txt && cd ..

# 启动后端服务 (新开一个终端)
cd backend && python3 main.py

# 启动前端服务 (新开另一个终端)
cd frontend && npm run dev
# 或者使用启动脚本
./start-web.sh

# 前端访问：http://localhost:5000
# 后端 API：http://localhost:3000
```

## 🔧 环境变量同步

### 不同系统的自动加载设置

#### Linux 系统

```bash
# 对于 bash 用户
echo '# CCFPSM 自动加载环境变量' >> ~/.bashrc
echo 'if [ -f "$HOME/.CCFPSM/global_env.sh" ]; then' >> ~/.bashrc
echo '    source "$HOME/.CCFPSM/global_env.sh"' >> ~/.bashrc
echo 'fi' >> ~/.bashrc
source ~/.bashrc

# 对于 zsh 用户
echo '# CCFPSM 自动加载环境变量' >> ~/.zshrc
echo 'if [ -f "$HOME/.CCFPSM/global_env.sh" ]; then' >> ~/.zshrc
echo '    source "$HOME/.CCFPSM/global_env.sh"' >> ~/.zshrc
echo 'fi' >> ~/.zshrc
source ~/.zshrc
```

#### macOS 系统

```bash
# macOS 默认使用 zsh
echo '# CCFPSM 自动加载环境变量' >> ~/.zshrc
echo 'if [ -f "$HOME/.CCFPSM/global_env.sh" ]; then' >> ~/.zshrc
echo '    source "$HOME/.CCFPSM/global_env.sh"' >> ~/.zshrc
echo 'fi' >> ~/.zshrc
source ~/.zshrc

# 如果使用 bash
echo '# CCFPSM 自动加载环境变量' >> ~/.bash_profile
echo 'if [ -f "$HOME/.CCFPSM/global_env.sh" ]; then' >> ~/.bash_profile
echo '    source "$HOME/.CCFPSM/global_env.sh"' >> ~/.bash_profile
echo 'fi' >> ~/.bash_profile
source ~/.bash_profile
```

#### Windows 系统

```bash
# Git Bash
echo '# CCFPSM 自动加载环境变量' >> ~/.bashrc
echo 'if [ -f "$HOME/.CCFPSM/global_env.sh" ]; then' >> ~/.bashrc
echo '    source "$HOME/.CCFPSM/global_env.sh"' >> ~/.bashrc
echo 'fi' >> ~/.bashrc
source ~/.bashrc

# WSL (按 Linux 方法设置)
echo '# CCFPSM 自动加载环境变量' >> ~/.bashrc
echo 'if [ -f "$HOME/.CCFPSM/global_env.sh" ]; then' >> ~/.bashrc
echo '    source "$HOME/.CCFPSM/global_env.sh"' >> ~/.bashrc
echo 'fi' >> ~/.bashrc
source ~/.bashrc
```

### 手动刷新环境变量

```bash
# 在当前终端刷新环境变量 (所有系统通用)
source ~/.CCFPSM/global_env.sh
```

## 🌐 Web 界面功能

### 主要特性
- **现代化界面**: 基于 Vue 3 + Element Plus 构建的响应式界面
- **供应商管理**: 可视化添加、编辑、删除供应商配置
- **一键切换**: 快速切换当前使用的供应商，无需命令行操作
- **批量操作**: 支持批量导入供应商配置，提高配置效率
- **健康监测**: 
  - 单个供应商健康检查
  - 批量检查所有供应商状态
  - 实时显示响应时间和连接状态
- **实时状态**: 显示当前激活的配置信息和环境变量
- **配置导入导出**: 支持配置文件的导入和导出
- **智能解析**: 自动识别多种配置格式，包容性强

### 使用流程
1. **启动服务**: 启动前后端服务后访问 http://localhost:5000
2. **添加供应商**: 使用界面添加或批量导入供应商配置
3. **健康检查**: 检查供应商连接状态确保可用性
4. **一键切换**: 选择要使用的供应商并一键切换
5. **环境生效**: 按提示在终端执行命令使配置生效

## 📖 命令详解

### 供应商管理
```bash
# 添加供应商
claude-proxy add <名称> <token> <base_url>

# 支持两种 token 类型：
# AUTH_TOKEN: 一般格式的认证token
# API_KEY: sk-ant-api03- 开头的官方API密钥

# 更新供应商
claude-proxy update <名称> <新token> <新url>

# 删除供应商
claude-proxy remove <名称>

# 切换供应商
claude-proxy switch <名称>
```

### 状态查看
```bash
# 列出所有供应商
claude-proxy list

# 查看当前供应商
claude-proxy current

# 检查健康状态
claude-proxy health <名称>    # 检查指定供应商
claude-proxy health           # 检查当前供应商
claude-proxy health-all       # 检查所有供应商
```

## ⚙️ 配置文件

配置存储在 `~/.CCFPSM/` 目录：

- `providers.json`: 供应商配置列表
- `current`: 当前激活的供应商
- `global_env.sh`: 全局环境变量文件

### 配置文件格式

```json
[
  {
    "name": "official",
    "auth_token": "",
    "api_key": "sk-ant-api03-your-key",
    "base_url": "https://api.anthropic.com"
  },
  {
    "name": "proxy1", 
    "auth_token": "your-auth-token",
    "api_key": "",
    "base_url": "https://proxy.example.com"
  }
]
```

## 🔧 故障排除

### Linux 系统常见问题

1. **命令未找到**
   ```bash
   # 检查安装路径
   which claude-proxy
   
   # 如果未找到，重新设置 PATH
   export PATH="/usr/local/bin:$PATH"
   # 或
   export PATH="$HOME/.local/bin:$PATH"
   
   # 永久设置
   echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
   source ~/.bashrc
   ```

2. **权限问题**
   ```bash
   # 检查文件权限
   ls -la ~/.local/bin/claude-proxy
   
   # 修复权限
   chmod +x ~/.local/bin/claude-proxy
   ```

3. **jq 未安装**
   ```bash
   # Ubuntu/Debian
   sudo apt-get install jq
   
   # CentOS/RHEL
   sudo yum install jq
   ```

### macOS 系统常见问题

1. **Homebrew 未安装**
   ```bash
   # 安装 Homebrew
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   
   # 安装依赖
   brew install jq git
   ```

2. **PATH 问题**
   ```bash
   # 检查 shell 类型
   echo $SHELL
   
   # 对于 zsh (macOS 默认)
   echo 'export PATH="/usr/local/bin:$PATH"' >> ~/.zshrc
   source ~/.zshrc
   
   # 对于 bash
   echo 'export PATH="/usr/local/bin:$PATH"' >> ~/.bash_profile
   source ~/.bash_profile
   ```

### Windows 系统常见问题

1. **Git Bash 问题**
   ```bash
   # 确保安装了 Git for Windows
   # 下载地址：https://git-scm.com/download/win
   
   # 检查 jq 安装
   which jq
   
   # 如果未找到，下载 jq.exe 到 Git 安装目录
   # 通常是：C:\Program Files\Git\usr\bin\
   ```

2. **WSL 问题**
   ```bash
   # 检查 WSL 版本
   wsl --list --verbose
   
   # 更新 WSL
   wsl --update
   
   # 在 WSL 中按 Linux 方法解决问题
   ```

3. **路径问题**
   ```bash
   # Windows 路径转换
   # 确保在 Git Bash 或 WSL 中运行命令
   pwd
   ls -la
   ```

### Web 界面问题

#### Node.js 相关

```bash
# 检查 Node.js 版本 (需要 14+ 版本)
node --version
npm --version

# Linux/macOS 安装 Node.js
# 方法1: 使用包管理器
sudo apt-get install nodejs npm  # Ubuntu
brew install node                 # macOS

# 方法2: 从官网下载
# https://nodejs.org/
```

#### Python 相关

```bash
# 检查 Python 版本 (需要 3.8+ 版本)
python3 --version
pip3 --version

# Linux 安装 Python
sudo apt-get install python3 python3-pip  # Ubuntu
sudo yum install python3 python3-pip      # CentOS

# macOS 安装 Python
brew install python

# Windows 安装 Python
# 从官网下载：https://www.python.org/downloads/
```

### 通用解决方案

1. **环境变量未生效**
   ```bash
   # 手动刷新
   source ~/.CCFPSM/global_env.sh
   
   # 或重启终端
   ```

2. **重置配置**
   ```bash
   # 备份现有配置
   cp -r ~/.CCFPSM ~/.CCFPSM.backup
   
   # 删除配置重新开始
   rm -rf ~/.CCFPSM
   ```

3. **检查日志**
   ```bash
   # 运行时添加调试信息
   DEBUG=1 claude-proxy list
   
   # 查看详细错误
   claude-proxy list --verbose
   ```

## 🤝 贡献

欢迎提交 Issue 和 Pull Request！

1. Fork 项目
2. 创建功能分支 (`git checkout -b feature/NewFeature`)
3. 提交更改 (`git commit -m 'Add NewFeature'`)
4. 推送分支 (`git push origin feature/NewFeature`)
5. 创建 Pull Request

## 📄 许可证

MIT License - 查看 [LICENSE](LICENSE) 文件

---

<div align="center">

**如果这个项目对您有帮助，请给个 ⭐ Star！**

Made with ❤️ by [qxd-ljy](https://github.com/qxd-ljy)

</div>
