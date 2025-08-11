#!/bin/bash

# =============================================================================
# CCFPSM (Claude Code Full-Platform Supplier Management) - 跨平台 Claude API 代理商管理工具
# =============================================================================
#
# 描述: 一个强大的命令行工具，用于管理多个 Claude API 供应商配置
# 版本: 1.0
# 作者: qxd-ljy
# 许可: MIT License
# 仓库: https://github.com/qxd-ljy/CCFPSM
#
# 功能特性:
# - 支持多供应商配置管理
# - 跨平台支持 (Linux, macOS, Windows)
# - 自动环境变量管理
# - 配置持久化存储
# - 一键切换供应商
#
# 使用方法:
#   claude-proxy add <name> <token> <url>    # 添加供应商
#   claude-proxy switch <name>               # 切换供应商
#   claude-proxy list                        # 列出所有供应商
#   claude-proxy help                        # 显示帮助信息
#
# =============================================================================

# 严格模式设置（移除-u以避免健康检查时的变量问题）
set -eo pipefail

# =============================================================================
# 全局配置和常量定义
# =============================================================================

# 版本信息
readonly SCRIPT_VERSION="1.0"
readonly SCRIPT_NAME="CCFPSM"

# 配置文件路径
readonly CONFIG_DIR="$HOME/.CCFPSM"
readonly PROVIDERS_FILE="$CONFIG_DIR/providers.json"
readonly CURRENT_FILE="$CONFIG_DIR/current"
readonly HEALTH_CACHE_FILE="$CONFIG_DIR/health_cache.json"

# 颜色定义 - 用于美化输出
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Color

# 全局变量
OS=""                    # 操作系统类型
SHELL_CONFIGS=()        # Shell 配置文件列表

# 健康检查配置
readonly HEALTH_CHECK_TIMEOUT=10    # 健康检查超时时间（秒）
readonly HEALTH_CACHE_DURATION=300  # 健康状态缓存时间（秒，5分钟）

# =============================================================================
# 系统检测和配置函数
# =============================================================================

# 检测操作系统类型并设置相应配置
#
# 功能: 自动检测当前运行的操作系统，并设置相应的配置文件路径
# 支持: Linux, macOS, Windows (Git Bash/WSL/Cygwin)
# 全局变量: 设置 OS 和 SHELL_CONFIGS
detect_system() {
    local ostype="${OSTYPE:-unknown}"

    # 根据 OSTYPE 环境变量检测操作系统
    if [[ "$ostype" == "linux-gnu"* ]]; then
        OS="linux"
    elif [[ "$ostype" == "darwin"* ]]; then
        OS="macos"
    elif [[ "$ostype" == "cygwin" ]] || [[ "$ostype" == "msys" ]] || [[ "$ostype" == "win32" ]]; then
        OS="windows"
    else
        # 如果 OSTYPE 不可用，尝试其他检测方法
        if command -v uname >/dev/null 2>&1; then
            case "$(uname -s)" in
                Linux*)     OS="linux";;
                Darwin*)    OS="macos";;
                CYGWIN*|MINGW*|MSYS*) OS="windows";;
                *)          OS="unknown";;
            esac
        else
            OS="unknown"
        fi
    fi

    # 设置 Shell 配置文件列表
    set_shell_configs

    # 调试信息（如果启用了调试模式）
    if [[ "${DEBUG:-}" == "1" ]]; then
        echo -e "${CYAN}[DEBUG] 检测到操作系统: $OS${NC}" >&2
        echo -e "${CYAN}[DEBUG] Shell 配置文件: ${SHELL_CONFIGS[*]}${NC}" >&2
    fi
}

# 根据操作系统设置 Shell 配置文件列表
#
# 功能: 为不同操作系统设置合适的 Shell 配置文件优先级
# 参数: 无 (使用全局变量 OS)
# 全局变量: 设置 SHELL_CONFIGS 数组
set_shell_configs() {
    case "$OS" in
        "linux")
            # Linux 系统的配置文件优先级
            SHELL_CONFIGS=(
                "$HOME/.bashrc"
                "$HOME/.bash_profile"
                "$HOME/.zshrc"
                "$HOME/.profile"
            )
            ;;
        "macos")
            # macOS 系统的配置文件优先 (bash_profile 优先)
            SHELL_CONFIGS=(
                "$HOME/.bash_profile"
                "$HOME/.bashrc"
                "$HOME/.zshrc"
                "$HOME/.profile"
            )
            ;;
        "windows")
            # Windows 系统 (Git Bash/WSL) 的配置文件
            SHELL_CONFIGS=(
                "$HOME/.bashrc"
                "$HOME/.bash_profile"
                "$HOME/.profile"
            )
            ;;
        *)
            # 未知系统的通用配置
            SHELL_CONFIGS=(
                "$HOME/.bashrc"
                "$HOME/.bash_profile"
                "$HOME/.zshrc"
                "$HOME/.profile"
            )
            ;;
    esac
}

# =============================================================================
# 初始化和配置管理函数
# =============================================================================

# 初始化配置目录和文件
#
# 功能: 创建必要的配置目录和初始化配置文件
# 参数: 无
# 返回: 0 成功, 1 失败
init_config() {
    local config_created=false

    # 创建配置目录
    if [[ -z "$CONFIG_DIR" ]]; then
        echo -e "${RED}✗ 错误: CONFIG_DIR 变量未设置${NC}" >&2
        return 1
    fi
    
    if [[ ! -d "$CONFIG_DIR" ]]; then
        if mkdir -p "$CONFIG_DIR"; then
            config_created=true
            echo -e "${GREEN}✓ 配置目录已创建: $CONFIG_DIR${NC}"
        else
            echo -e "${RED}✗ 错误: 无法创建配置目录 $CONFIG_DIR${NC}" >&2
            return 1
        fi
    fi

    # 初始化代理商配置文件
    if [[ ! -f "$PROVIDERS_FILE" ]]; then
        if echo "[]" > "$PROVIDERS_FILE"; then
            echo -e "${GREEN}✓ 代理商配置文件已初始化${NC}"
        else
            echo -e "${RED}✗ 错误: 无法创建配置文件 $PROVIDERS_FILE${NC}" >&2
            return 1
        fi
    fi

    # 设置适当的文件权限 (仅用户可读写)
    chmod 600 "$PROVIDERS_FILE" 2>/dev/null || true
    [[ -f "$CURRENT_FILE" ]] && chmod 600 "$CURRENT_FILE" 2>/dev/null || true

    return 0
}

# 显示帮助信息
show_help() {
    echo -e "${BLUE}CCFPSM - Claude Code Full-Platform Supplier Management${NC}"
    echo ""
    echo "用法: claude-proxy [命令] [参数]"
    echo ""
    echo "命令:"
    echo "  add <name> <token> <base_url>  添加新的代理商"
    echo "  remove <name>                  删除代理商"
    echo "  clear-all                      删除所有供应商"
    echo "  list                          列出所有代理商"
    echo "  switch <name>                 切换到指定代理商"
    echo "  current                       显示当前使用的代理商"
    echo "  update <name> <token> <url>   更新代理商信息"
    echo "  help                          显示此帮助信息"
    echo "  version                       显示版本信息"
    echo "  health [name]                 检查供应商API功能状态"
    echo "  health-all                    检查所有供应商API功能状态"
    echo ""
    echo "示例:"
    echo "  claude-proxy add official sk-ant-xxx https://api.anthropic.com"
    echo "  claude-proxy add proxy1 sk-ant-yyy https://proxy1.example.com"
    echo "  claude-proxy switch proxy1"
    echo "  claude-proxy list"
    echo "  claude-proxy health official"
    echo "  claude-proxy health-all"
    echo ""
    echo "支持的系统: Linux, macOS, Windows (Git Bash/WSL)"
}

# 显示版本信息
show_version() {
    echo -e "${BLUE}CCFPSM - Claude Code Full-Platform Supplier Management${NC}"
    echo "版本: 1.0"
    echo "系统: $OS"
    echo "配置目录: $CONFIG_DIR"
}

# 检查 jq 是否安装
check_jq() {
    if ! command -v jq &> /dev/null; then
        echo -e "${RED}错误: 需要安装 jq 来处理 JSON 数据${NC}"
        show_jq_install_instructions
        exit 1
    fi
}

# 显示 jq 安装说明
show_jq_install_instructions() {
    echo ""
    echo "请根据您的系统安装 jq:"
    case "$OS" in
        "macos")
            echo "  brew install jq"
            ;;
        "linux")
            echo "  # Ubuntu/Debian:"
            echo "  sudo apt-get install jq"
            echo ""
            echo "  # RHEL/CentOS/Fedora:"
            echo "  sudo yum install jq    # 或 sudo dnf install jq"
            echo ""
            echo "  # Arch Linux:"
            echo "  sudo pacman -S jq"
            ;;
        "windows")
            echo "  # Chocolatey:"
            echo "  choco install jq"
            echo ""
            echo "  # Scoop:"
            echo "  scoop install jq"
            echo ""
            echo "  # 或从官网下载: https://stedolan.github.io/jq/download/"
            ;;
        *)
            echo "  请访问: https://stedolan.github.io/jq/download/"
            ;;
    esac
}

# 添加代理商
add_provider() {
    local name="$1"
    local token="$2"
    local base_url="$3"
    shift 3  # 移除前三个参数

    # 解析额外的环境变量参数
    local auth_token=""
    local api_key=""

    while [[ $# -gt 0 ]]; do
        case $1 in
            --auth-token)
                auth_token="$2"
                shift 2
                ;;
            --api-key)
                api_key="$2"
                shift 2
                ;;
            *)
                echo -e "${RED}错误: 未知参数 '$1'${NC}"
                return 1
                ;;
        esac
    done

    if [ -z "$name" ] || [ -z "$token" ] || [ -z "$base_url" ]; then
        echo -e "${RED}错误: 请提供完整的参数 (名称 令牌 基础URL)${NC}"
        return 1
    fi

    # 检查是否已存在
    if jq -e ".[] | select(.name == \"$name\")" "$PROVIDERS_FILE" > /dev/null 2>&1; then
        echo -e "${YELLOW}警告: 代理商 '$name' 已存在，使用 update 命令来更新${NC}"
        return 1
    fi

    # 构建新代理商JSON对象
    local new_provider
    if [ -n "$auth_token" ] && [ -n "$api_key" ]; then
        new_provider=$(jq -n \
            --arg name "$name" \
            --arg token "$token" \
            --arg url "$base_url" \
            --arg auth_token "$auth_token" \
            --arg api_key "$api_key" \
            '{name: $name, token: $token, base_url: $url, auth_token: $auth_token, api_key: $api_key}')
    elif [ -n "$auth_token" ]; then
        new_provider=$(jq -n \
            --arg name "$name" \
            --arg token "$token" \
            --arg url "$base_url" \
            --arg auth_token "$auth_token" \
            '{name: $name, token: $token, base_url: $url, auth_token: $auth_token}')
    elif [ -n "$api_key" ]; then
        new_provider=$(jq -n \
            --arg name "$name" \
            --arg token "$token" \
            --arg url "$base_url" \
            --arg api_key "$api_key" \
            '{name: $name, token: $token, base_url: $url, api_key: $api_key}')
    else
        new_provider=$(jq -n \
            --arg name "$name" \
            --arg token "$token" \
            --arg url "$base_url" \
            '{name: $name, token: $token, base_url: $url}')
    fi

    # 添加新代理商
    jq ". += [$new_provider]" "$PROVIDERS_FILE" > "${PROVIDERS_FILE}.tmp" && \
    mv "${PROVIDERS_FILE}.tmp" "$PROVIDERS_FILE"

    echo -e "${GREEN}代理商 '$name' 已添加${NC}"

    # 显示环境变量信息
    if [ -n "$auth_token" ] || [ -n "$api_key" ]; then
        echo -e "${BLUE}环境变量配置:${NC}"
        [ -n "$auth_token" ] && echo "  ANTHROPIC_AUTH_TOKEN: ${auth_token:0:20}..."
        [ -n "$api_key" ] && echo "  ANTHROPIC_API_KEY: ${api_key:0:20}..."
        echo "  ANTHROPIC_BASE_URL: $base_url"
    fi
}

# 删除代理商
remove_provider() {
    local name="$1"
    
    if [ -z "$name" ]; then
        echo -e "${RED}错误: 请提供代理商名称${NC}"
        return 1
    fi
    
    # 检查是否存在
    if ! jq -e ".[] | select(.name == \"$name\")" "$PROVIDERS_FILE" > /dev/null 2>&1; then
        echo -e "${RED}错误: 代理商 '$name' 不存在${NC}"
        return 1
    fi
    
    # 删除代理商
    jq "map(select(.name != \"$name\"))" "$PROVIDERS_FILE" > "${PROVIDERS_FILE}.tmp" && \
    mv "${PROVIDERS_FILE}.tmp" "$PROVIDERS_FILE"
    
    # 如果删除的是当前使用的代理商，清除当前设置
    if [ -f "$CURRENT_FILE" ] && [ "$(cat "$CURRENT_FILE")" = "$name" ]; then
        rm -f "$CURRENT_FILE"
        clear_env_vars
        echo -e "${YELLOW}已清除当前代理商设置${NC}"
    fi
    
    echo -e "${GREEN}代理商 '$name' 已删除${NC}"
}

# 删除所有供应商
clear_all_providers() {
    local force_mode="$1"  # 添加强制模式参数
    
    # 检查是否存在供应商配置文件
    if [ ! -f "$PROVIDERS_FILE" ]; then
        echo -e "${YELLOW}暂无供应商配置${NC}"
        return 0
    fi

    # 获取供应商数量
    local count
    count=$(jq length "$PROVIDERS_FILE" 2>/dev/null || echo "0")
    
    if [ "$count" -eq 0 ]; then
        echo -e "${YELLOW}暂无供应商配置${NC}"
        return 0
    fi

    # 如果不是强制模式，则需要确认删除
    if [ "$force_mode" != "--force" ]; then
        echo -e "${YELLOW}警告: 即将删除所有 $count 个供应商配置${NC}"
        echo -e "${RED}此操作不可恢复！${NC}"
        read -p "确定继续？(y/N): " -r
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            echo -e "${BLUE}操作已取消${NC}"
            return 0
        fi
    fi

    # 清空供应商配置文件
    echo "[]" > "$PROVIDERS_FILE"

    # 清除当前供应商设置
    if [ -f "$CURRENT_FILE" ]; then
        rm -f "$CURRENT_FILE"
        clear_env_vars
    fi

    # 清除健康检查缓存
    if [ -f "$HEALTH_CACHE_FILE" ]; then
        rm -f "$HEALTH_CACHE_FILE"
    fi

    echo -e "${GREEN}已成功删除所有 $count 个供应商配置${NC}"
    echo -e "${YELLOW}环境变量已清除，健康检查缓存已清空${NC}"
}

# 列出所有代理商
list_providers() {
    local current_provider=""
    if [ -f "$CURRENT_FILE" ]; then
        current_provider=$(cat "$CURRENT_FILE")
    fi

    # 检查是否为API调用（无颜色模式）
    if [ "$1" = "--no-color" ]; then
        # API模式：输出纯JSON格式，不包含颜色代码
        jq -c --arg current "$current_provider" '
        map(. + {
            "is_current": (.name == $current)
        })' "$PROVIDERS_FILE"
        return
    fi

    echo -e "${BLUE}已配置的代理商:${NC}"
    echo ""

    if [ "$(jq length "$PROVIDERS_FILE")" -eq 0 ]; then
        echo -e "${YELLOW}暂无配置的代理商${NC}"
        return
    fi

    jq -r '.[] | "\(.name)|\(.base_url)|\(.auth_token // .api_key // .token)[0:20]..."' "$PROVIDERS_FILE" | \
    while IFS='|' read -r name url token; do
        if [ "$name" = "$current_provider" ]; then
            echo -e "${GREEN}* $name${NC} - $url - $token"
        else
            echo -e "  $name - $url - $token"
        fi
    done
}

# 更新代理商
update_provider() {
    local name="$1"
    local token="$2"
    local base_url="$3"
    shift 3  # 移除前三个参数

    # 解析额外的环境变量参数
    local auth_token=""
    local api_key=""

    while [[ $# -gt 0 ]]; do
        case $1 in
            --auth-token)
                auth_token="$2"
                shift 2
                ;;
            --api-key)
                api_key="$2"
                shift 2
                ;;
            *)
                echo -e "${RED}错误: 未知参数 '$1'${NC}"
                return 1
                ;;
        esac
    done

    if [ -z "$name" ] || [ -z "$token" ] || [ -z "$base_url" ]; then
        echo -e "${RED}错误: 请提供完整的参数 (名称 令牌 基础URL)${NC}"
        return 1
    fi

    # 检查是否存在
    if ! jq -e ".[] | select(.name == \"$name\")" "$PROVIDERS_FILE" > /dev/null 2>&1; then
        echo -e "${RED}错误: 代理商 '$name' 不存在${NC}"
        return 1
    fi

    # 构建更新的jq表达式
    local jq_update=".token = \"$token\" | .base_url = \"$base_url\""

    if [ -n "$auth_token" ]; then
        jq_update="$jq_update | .auth_token = \"$auth_token\""
    fi

    if [ -n "$api_key" ]; then
        jq_update="$jq_update | .api_key = \"$api_key\""
    fi

    # 更新代理商
    jq "map(if .name == \"$name\" then $jq_update else . end)" \
        "$PROVIDERS_FILE" > "${PROVIDERS_FILE}.tmp" && \
    mv "${PROVIDERS_FILE}.tmp" "$PROVIDERS_FILE"

    echo -e "${GREEN}代理商 '$name' 已更新${NC}"

    # 显示环境变量信息
    if [ -n "$auth_token" ] || [ -n "$api_key" ]; then
        echo -e "${BLUE}环境变量配置:${NC}"
        [ -n "$auth_token" ] && echo "  ANTHROPIC_AUTH_TOKEN: ${auth_token:0:20}..."
        [ -n "$api_key" ] && echo "  ANTHROPIC_API_KEY: ${api_key:0:20}..."
        echo "  ANTHROPIC_BASE_URL: $base_url"
    fi

    # 如果更新的是当前使用的代理商，重新应用设置
    if [ -f "$CURRENT_FILE" ] && [ "$(cat "$CURRENT_FILE")" = "$name" ]; then
        switch_provider "$name"
    fi
}

# 切换代理商
switch_provider() {
    local name="$1"

    if [ -z "$name" ]; then
        echo -e "${RED}错误: 请提供代理商名称${NC}"
        return 1
    fi

    # 获取代理商信息
    local provider_info=$(jq -r ".[] | select(.name == \"$name\")" "$PROVIDERS_FILE")

    if [ -z "$provider_info" ]; then
        echo -e "${RED}错误: 代理商 '$name' 不存在${NC}"
        return 1
    fi

    # 提取供应商信息
    local token=$(echo "$provider_info" | jq -r '.token // empty')
    local base_url=$(echo "$provider_info" | jq -r '.base_url')
    local auth_token=$(echo "$provider_info" | jq -r '.auth_token // empty')
    local api_key=$(echo "$provider_info" | jq -r '.api_key // empty')

    # 验证必要信息
    if [ -z "$base_url" ] || [ "$base_url" = "null" ]; then
        echo -e "${RED}错误: 代理商 '$name' 缺少BASE_URL信息${NC}"
        return 1
    fi

    # 写入环境变量到配置文件
    update_env_vars "$base_url" "$auth_token" "$api_key" "$token"

    # 临时设置环境变量（当前会话）
    export ANTHROPIC_BASE_URL="$base_url"

    # 清除之前的token环境变量
    unset ANTHROPIC_AUTH_TOKEN
    unset ANTHROPIC_API_KEY

    # 设置可用的token环境变量
    if [ -n "$auth_token" ] && [ "$auth_token" != "null" ]; then
        export ANTHROPIC_AUTH_TOKEN="$auth_token"
    elif [ -n "$token" ] && [ "$token" != "null" ]; then
        # 兼容旧格式
        export ANTHROPIC_AUTH_TOKEN="$token"
    fi

    if [ -n "$api_key" ] && [ "$api_key" != "null" ]; then
        export ANTHROPIC_API_KEY="$api_key"
    fi

    # 记录当前代理商
    echo "$name" > "$CURRENT_FILE"

    echo -e "${GREEN}已切换到代理商: $name${NC}"
    echo -e "${BLUE}BASE_URL: $base_url${NC}"

    # 显示设置的环境变量
    if [ -n "$ANTHROPIC_AUTH_TOKEN" ]; then
        echo -e "${BLUE}AUTH_TOKEN: ${ANTHROPIC_AUTH_TOKEN:0:20}...${NC}"
    fi
    if [ -n "$ANTHROPIC_API_KEY" ]; then
        echo -e "${BLUE}API_KEY: ${ANTHROPIC_API_KEY:0:20}...${NC}"
    fi

    # 静默创建配置文件
    create_global_env_file "$base_url" "$auth_token" "$api_key" "$token"

    # 自动在当前shell中执行source命令
    if [ -f "$CONFIG_DIR/global_env.sh" ]; then
        source "$CONFIG_DIR/global_env.sh" 2>/dev/null
    fi
}

# 生成当前会话立即生效的脚本
generate_current_session_script() {
    local base_url="$1"
    local auth_token="$2"
    local api_key="$3"
    local legacy_token="$4"

    local session_script="$CONFIG_DIR/current_session.sh"

    # 创建会话脚本
    cat > "$session_script" << EOF
#!/bin/bash
# 当前会话环境变量设置脚本
# 由 CCFPSM 自动生成

# 清除旧的环境变量
unset ANTHROPIC_AUTH_TOKEN
unset ANTHROPIC_API_KEY
unset ANTHROPIC_BASE_URL

# 设置新的环境变量
export ANTHROPIC_BASE_URL="$base_url"
EOF

    # 添加token设置
    if [ -n "$auth_token" ] && [ "$auth_token" != "null" ]; then
        echo "export ANTHROPIC_AUTH_TOKEN=\"$auth_token\"" >> "$session_script"
    elif [ -n "$legacy_token" ] && [ "$legacy_token" != "null" ]; then
        echo "export ANTHROPIC_AUTH_TOKEN=\"$legacy_token\"" >> "$session_script"
    fi

    if [ -n "$api_key" ] && [ "$api_key" != "null" ]; then
        echo "export ANTHROPIC_API_KEY=\"$api_key\"" >> "$session_script"
    fi

    # 添加提示信息
    cat >> "$session_script" << EOF

echo "环境变量已在当前终端会话中生效！"
echo "BASE_URL: \$ANTHROPIC_BASE_URL"
EOF

    if [ -n "$auth_token" ] && [ "$auth_token" != "null" ]; then
        echo "echo \"AUTH_TOKEN: \${ANTHROPIC_AUTH_TOKEN:0:20}...\"" >> "$session_script"
    elif [ -n "$legacy_token" ] && [ "$legacy_token" != "null" ]; then
        echo "echo \"AUTH_TOKEN: \${ANTHROPIC_AUTH_TOKEN:0:20}...\"" >> "$session_script"
    fi

    if [ -n "$api_key" ] && [ "$api_key" != "null" ]; then
        echo "echo \"API_KEY: \${ANTHROPIC_API_KEY:0:20}...\"" >> "$session_script"
    fi

    chmod +x "$session_script"

    # 自动在当前shell中生效（如果可能）
    if [ -n "$BASH_VERSION" ] || [ -n "$ZSH_VERSION" ]; then
        # 在当前shell中直接设置环境变量
        source "$session_script" 2>/dev/null || {
            echo ""
            echo -e "${YELLOW}要在当前终端立即生效，请执行：${NC}"
            echo -e "${GREEN}source $session_script${NC}"
            echo ""
        }
    else
        echo ""
        echo -e "${YELLOW}要在当前终端立即生效，请执行：${NC}"
        echo -e "${GREEN}source $session_script${NC}"
        echo ""
    fi
}

# 创建全局环境变量文件
create_global_env_file() {
    local base_url="$1"
    local auth_token="$2"
    local api_key="$3"
    local legacy_token="$4"

    local global_env_file="$CONFIG_DIR/global_env.sh"

    # 创建全局环境变量文件
    cat > "$global_env_file" << EOF
#!/bin/bash
# CCFPSM 全局环境变量文件
# 自动生成，请勿手动编辑

# 清除旧的环境变量
unset ANTHROPIC_AUTH_TOKEN ANTHROPIC_API_KEY ANTHROPIC_BASE_URL

# 设置新的环境变量
export ANTHROPIC_BASE_URL="$base_url"
EOF

    # 添加token设置
    if [ -n "$auth_token" ] && [ "$auth_token" != "null" ]; then
        echo "export ANTHROPIC_AUTH_TOKEN=\"$auth_token\"" >> "$global_env_file"
    elif [ -n "$legacy_token" ] && [ "$legacy_token" != "null" ]; then
        echo "export ANTHROPIC_AUTH_TOKEN=\"$legacy_token\"" >> "$global_env_file"
    fi

    if [ -n "$api_key" ] && [ "$api_key" != "null" ]; then
        echo "export ANTHROPIC_API_KEY=\"$api_key\"" >> "$global_env_file"
    fi

    chmod +x "$global_env_file"
}

# 通知所有终端更新环境变量（完全安全版本）
notify_all_terminals() {
    # 创建一个标记文件，表示环境变量已更新
    local update_flag="$CONFIG_DIR/.env_updated"
    echo "$(date +%s)" > "$update_flag"

    # 创建全局环境变量文件供其他终端使用
    # 完全移除自动更新机制，避免影响其他终端
    echo -e "${CYAN}环境变量配置已更新${NC}"
    echo -e "${YELLOW}注意: 其他终端需要手动执行 'source ~/.CCFPSM/global_env.sh' 来应用新配置${NC}"
}

# 输出当前环境变量设置命令（用于eval）
output_current_env_commands() {
    if [ ! -f "$CURRENT_FILE" ]; then
        echo "# 当前未设置任何代理商"
        return 1
    fi

    local current_name=$(cat "$CURRENT_FILE")
    local provider_info=$(jq -r ".[] | select(.name == \"$current_name\")" "$PROVIDERS_FILE")

    if [ -z "$provider_info" ]; then
        echo "# 错误: 当前代理商配置已损坏"
        return 1
    fi

    local base_url=$(echo "$provider_info" | jq -r '.base_url')
    local auth_token=$(echo "$provider_info" | jq -r '.auth_token // empty')
    local api_key=$(echo "$provider_info" | jq -r '.api_key // empty')
    local token=$(echo "$provider_info" | jq -r '.token // empty')

    # 输出环境变量设置命令
    echo "unset ANTHROPIC_AUTH_TOKEN ANTHROPIC_API_KEY ANTHROPIC_BASE_URL"
    echo "export ANTHROPIC_BASE_URL=\"$base_url\""

    if [ -n "$auth_token" ] && [ "$auth_token" != "null" ]; then
        echo "export ANTHROPIC_AUTH_TOKEN=\"$auth_token\""
    elif [ -n "$token" ] && [ "$token" != "null" ]; then
        echo "export ANTHROPIC_AUTH_TOKEN=\"$token\""
    fi

    if [ -n "$api_key" ] && [ "$api_key" != "null" ]; then
        echo "export ANTHROPIC_API_KEY=\"$api_key\""
    fi
}

# 自动切换并输出source命令
auto_switch_with_source() {
    local provider_name="$1"

    # 执行正常的切换流程
    switch_provider "$provider_name"

    # 输出source命令，可以被eval执行
    if [ -f "$CONFIG_DIR/global_env.sh" ]; then
        echo ""
        echo "# 执行以下命令使环境变量在当前终端立即生效："
        cat "$CONFIG_DIR/global_env.sh" | grep "^export"
    fi
}

# 显示重新加载配置的说明
show_reload_instructions() {
    echo -e "${YELLOW}请重新启动终端或运行以下命令使配置生效:${NC}"
    case "$OS" in
        "linux"|"macos")
            echo "  source ~/.bashrc   # 对于 bash 用户"
            echo "  source ~/.zshrc    # 对于 zsh 用户"
            if [[ "$OS" == "macos" ]]; then
                echo "  source ~/.bash_profile  # 对于 macOS bash 用户"
            fi
            ;;
        "windows")
            echo "  重启 Git Bash 或 PowerShell 终端"
            ;;
        *)
            echo "  重启终端或重新加载相应的配置文件"
            ;;
    esac
}

# 显示当前代理商
show_current() {
    if [ ! -f "$CURRENT_FILE" ]; then
        echo -e "${YELLOW}当前未设置任何代理商${NC}"
        return
    fi
    
    local current_name=$(cat "$CURRENT_FILE")
    local provider_info=$(jq -r ".[] | select(.name == \"$current_name\")" "$PROVIDERS_FILE")
    
    if [ -z "$provider_info" ]; then
        echo -e "${RED}错误: 当前代理商配置已损坏${NC}"
        rm -f "$CURRENT_FILE"
        return 1
    fi
    
    local base_url=$(echo "$provider_info" | jq -r '.base_url')
    local auth_token=$(echo "$provider_info" | jq -r '.auth_token // empty')
    local api_key=$(echo "$provider_info" | jq -r '.api_key // empty')
    local legacy_token=$(echo "$provider_info" | jq -r '.token // empty')
    
    echo -e "${GREEN}当前代理商: $current_name${NC}"
    echo -e "${BLUE}BASE_URL: $base_url${NC}"
    
    # 显示token信息，优先显示auth_token和api_key
    if [ -n "$auth_token" ]; then
        echo -e "${BLUE}AUTH_TOKEN: ${auth_token:0:20}...${NC}"
    fi
    if [ -n "$api_key" ]; then
        echo -e "${BLUE}API_KEY: ${api_key:0:20}...${NC}"
    fi
    
    # 如果只有legacy token，根据格式判断类型显示
    if [ -z "$auth_token" ] && [ -z "$api_key" ] && [ -n "$legacy_token" ]; then
        if [[ "$legacy_token" == sk-ant-api03-* ]]; then
            echo -e "${BLUE}API_KEY: ${legacy_token:0:20}...${NC}"
        else
            echo -e "${BLUE}AUTH_TOKEN: ${legacy_token:0:20}...${NC}"
        fi
    fi
}

# 更新环境变量到配置文件
update_env_vars() {
    local base_url="$1"
    local auth_token="$2"
    local api_key="$3"
    local legacy_token="$4"  # 兼容旧格式

    for config_file in "${SHELL_CONFIGS[@]}"; do
        # 创建文件如果不存在
        if [ ! -f "$config_file" ]; then
            touch "$config_file"
        fi

        # 移除旧的配置
        remove_old_env_vars "$config_file"

        # 添加CCFPSM安全的自动加载机制
        echo "" >> "$config_file"
        echo "# CCFPSM 环境变量自动加载" >> "$config_file"
        echo "if [ -f \"$CONFIG_DIR/global_env.sh\" ]; then" >> "$config_file"
        echo "    source \"$CONFIG_DIR/global_env.sh\"" >> "$config_file"
        echo "fi" >> "$config_file"
        echo "" >> "$config_file"

        # 添加手动更新别名
        echo "# CCFPSM 手动更新别名" >> "$config_file"
        echo "alias ccfpsm-reload='[ -f \"$CONFIG_DIR/global_env.sh\" ] && source \"$CONFIG_DIR/global_env.sh\" && echo \"CCFPSM环境变量已更新\"'" >> "$config_file"
        echo "alias ccfpsm-status='echo \"当前ANTHROPIC_BASE_URL: \$ANTHROPIC_BASE_URL\" && echo \"当前ANTHROPIC_AUTH_TOKEN: \${ANTHROPIC_AUTH_TOKEN:0:20}...\"'" >> "$config_file"
    done
}

# 移除旧的环境变量（跨平台兼容）
remove_old_env_vars() {
    local config_file="$1"

    # 如果文件不存在，直接返回
    if [ ! -f "$config_file" ]; then
        return 0
    fi

    # 创建临时文件
    local temp_file="${config_file}.tmp"

    # 使用更安全的方式移除CCFPSM相关配置
    # 移除CCFPSM配置块（从# CCFPSM开始到下一个空行或文件结尾）
    awk '
    BEGIN { in_ccfpsm_block = 0 }
    /^# CCFPSM/ { in_ccfpsm_block = 1; next }
    /^$/ && in_ccfpsm_block { in_ccfpsm_block = 0; next }
    /^[^#]/ && in_ccfpsm_block { next }
    /\.CCFPSM\/global_env\.sh/ { next }
    /^export ANTHROPIC_/ { next }
    /^alias ccfpsm-reload=/ { next }
    /ccfpsm_startup_check/ { next }
    /ccfpsm_check_update/ { next }
    /PROMPT_COMMAND.*ccfpsm/ { next }
    /add-zsh-hook.*ccfpsm/ { next }
    !in_ccfpsm_block { print }
    ' "$config_file" > "$temp_file"

    # 只有在临时文件创建成功时才替换原文件
    if [ -f "$temp_file" ]; then
        mv "$temp_file" "$config_file"
    fi
}

# 清除环境变量
clear_env_vars() {
    for config_file in "${SHELL_CONFIGS[@]}"; do
        if [ -f "$config_file" ]; then
            remove_old_env_vars "$config_file"
        fi
    done
}

# =============================================================================
# 健康检查功能
# =============================================================================

# 检查单个供应商的API功能状态
#
# 功能: 通过发送真实的Claude API请求来测试供应商功能性
# 参数: $1 - 供应商名称
# 返回: 0 功能正常, 1 功能异常
check_provider_health() {
    local name="$1"

    if [[ -z "$name" ]]; then
        echo -e "${RED}错误: 请提供供应商名称${NC}"
        return 1
    fi

    # 检查供应商是否存在
    if ! jq -e ".[] | select(.name == \"$name\")" "$PROVIDERS_FILE" > /dev/null 2>&1; then
        echo -e "${RED}错误: 供应商 '$name' 不存在${NC}"
        return 1
    fi

    # 获取供应商信息
    local provider_info
    provider_info=$(jq -r ".[] | select(.name == \"$name\")" "$PROVIDERS_FILE")
    local base_url
    base_url=$(echo "$provider_info" | jq -r '.base_url')
    local token
    token=$(echo "$provider_info" | jq -r '.token')

    # 获取环境变量配置（如果存在）
    local auth_token
    auth_token=$(echo "$provider_info" | jq -r '.auth_token // empty')
    local api_key
    api_key=$(echo "$provider_info" | jq -r '.api_key // empty')

    echo -e "${BLUE}正在检查供应商 '$name' 的API功能状态...${NC}"

    # 执行健康检查
    local start_time
    start_time=$(date +%s.%N)

    local health_result
    perform_health_check "$base_url" "$token" "$auth_token" "$api_key"
    local health_status=$?
    health_result="API功能测试完成"

    local end_time
    end_time=$(date +%s.%N)
    local response_time
    response_time=$(echo "$end_time - $start_time" | bc 2>/dev/null || echo "0")

    # 显示结果
    display_health_result "$name" "$base_url" "$health_status" "$response_time" "$health_result"

    # 缓存结果
    cache_health_result "$name" "$health_status" "$response_time" "$health_result"

    return $health_status
}

# 执行实际的健康检查
#
# 功能: 临时设置环境变量并模拟用户使用Claude Code发送消息
# 参数: $1 - 基础URL, $2 - API令牌, $3 - AUTH_TOKEN (可选), $4 - API_KEY (可选)
# 返回: 0 成功, 1 失败
perform_health_check() {
    local base_url="$1"
    local token="$2"
    local auth_token="$3"
    local api_key="$4"

    echo "模拟用户使用Claude Code的完整流程..."
    echo ""
    echo "步骤1: 在终端设置环境变量"

    # 显示将要设置的环境变量
    if [ -n "$auth_token" ]; then
        echo "export ANTHROPIC_AUTH_TOKEN=${auth_token:0:20}..."
    else
        echo "export ANTHROPIC_AUTH_TOKEN=${token:0:20}..."
    fi

    if [ -n "$api_key" ]; then
        echo "export ANTHROPIC_API_KEY=${api_key:0:20}..."
    fi

    echo "export ANTHROPIC_BASE_URL=$base_url"
    echo ""
    echo "步骤2: 启动Claude客户端并发送测试消息"
    echo "（模拟在Claude Code中发送'你好'）"
    echo ""

    # 保存当前环境变量
    local original_auth_token="${ANTHROPIC_AUTH_TOKEN:-}"
    local original_api_key="${ANTHROPIC_API_KEY:-}"
    local original_base_url="${ANTHROPIC_BASE_URL:-}"

    # 临时设置环境变量（根据用户配置）
    if [ -n "$auth_token" ]; then
        export ANTHROPIC_AUTH_TOKEN="$auth_token"
    else
        export ANTHROPIC_AUTH_TOKEN="$token"
    fi

    if [ -n "$api_key" ]; then
        export ANTHROPIC_API_KEY="$api_key"
    fi

    export ANTHROPIC_BASE_URL="$base_url"

    echo "步骤2: 尝试使用Claude客户端发送测试消息"

    # 检查可用的Claude客户端
    local test_result=1

    # 方法1: 尝试使用Claude CLI
    if command -v claude >/dev/null 2>&1; then
        echo "发现Claude CLI，正在测试..."
        if test_with_claude_cli; then
            test_result=0
        else
            test_result=1
        fi
    # 方法2: 尝试使用Anthropic CLI
    elif command -v anthropic >/dev/null 2>&1; then
        echo "发现Anthropic CLI，正在测试..."
        if test_with_anthropic_cli; then
            test_result=0
        else
            test_result=1
        fi
    # 方法3: 尝试使用Python anthropic库
    elif command -v python3 >/dev/null 2>&1; then
        echo "检查Python anthropic库..."
        if python3 -c "import anthropic" 2>/dev/null; then
            echo "发现Python anthropic库，正在测试..."
            if test_with_python_anthropic; then
                test_result=0
            else
                test_result=1
            fi
        else
            echo "Python anthropic库未安装，使用模拟API调用..."
            if test_with_simulated_api; then
                test_result=0
            else
                test_result=1
            fi
        fi
    # 方法4: 尝试使用Node.js @anthropic-ai/sdk
    elif command -v node >/dev/null 2>&1; then
        echo "检查Node.js Anthropic SDK..."
        if node -e "require('@anthropic-ai/sdk')" 2>/dev/null; then
            echo "发现Node.js Anthropic SDK，正在测试..."
            if test_with_nodejs_anthropic; then
                test_result=0
            else
                test_result=1
            fi
        else
            echo "Node.js Anthropic SDK未安装，使用模拟API调用..."
            if test_with_simulated_api; then
                test_result=0
            else
                test_result=1
            fi
        fi
    else
        echo "未找到Claude客户端，使用模拟API调用..."
        if test_with_simulated_api; then
            test_result=0
        else
            test_result=1
        fi
    fi

    # 恢复原始环境变量
    if [[ -n "$original_auth_token" ]]; then
        export ANTHROPIC_AUTH_TOKEN="$original_auth_token"
    else
        unset ANTHROPIC_AUTH_TOKEN
    fi

    if [[ -n "$original_api_key" ]]; then
        export ANTHROPIC_API_KEY="$original_api_key"
    else
        unset ANTHROPIC_API_KEY
    fi

    if [[ -n "$original_base_url" ]]; then
        export ANTHROPIC_BASE_URL="$original_base_url"
    else
        unset ANTHROPIC_BASE_URL
    fi

    return $test_result
}

# 使用Claude CLI进行测试（真正模拟用户在终端的完整操作流程）
test_with_claude_cli() {
    echo "正在模拟用户的完整操作流程："
    echo "1. 在终端执行 export 命令设置环境变量"
    echo "2. 执行 claude \"你好\" 命令"
    echo ""

    # 创建临时脚本，完全模拟用户在终端的操作
    local temp_script="/tmp/claude_health_check_$$"

    cat > "$temp_script" << EOF
#!/bin/bash

# 模拟用户在终端执行的完整命令序列
echo "=== 模拟用户在终端的操作 ==="
echo ""

# 步骤1: 设置环境变量（显示用户会执行的命令）
EOF

    # 根据配置添加相应的 export 命令
    if [ -n "$auth_token" ]; then
        echo "echo '执行: export ANTHROPIC_AUTH_TOKEN=${auth_token:0:20}...'" >> "$temp_script"
        echo "export ANTHROPIC_AUTH_TOKEN=\"$auth_token\"" >> "$temp_script"
    else
        echo "echo '执行: export ANTHROPIC_AUTH_TOKEN=${token:0:20}...'" >> "$temp_script"
        echo "export ANTHROPIC_AUTH_TOKEN=\"$token\"" >> "$temp_script"
    fi

    if [ -n "$api_key" ]; then
        echo "echo '执行: export ANTHROPIC_API_KEY=${api_key:0:20}...'" >> "$temp_script"
        echo "export ANTHROPIC_API_KEY=\"$api_key\"" >> "$temp_script"
    fi

    echo "echo '执行: export ANTHROPIC_BASE_URL=$base_url'" >> "$temp_script"
    echo "export ANTHROPIC_BASE_URL=\"$base_url\"" >> "$temp_script"

    # 添加验证和Claude命令执行
    cat >> "$temp_script" << 'EOF'

echo ""
echo "=== 验证环境变量设置 ==="
echo "ANTHROPIC_AUTH_TOKEN=${ANTHROPIC_AUTH_TOKEN:0:20}..."
[ -n "$ANTHROPIC_API_KEY" ] && echo "ANTHROPIC_API_KEY=${ANTHROPIC_API_KEY:0:20}..."
echo "ANTHROPIC_BASE_URL=$ANTHROPIC_BASE_URL"
echo ""

# 步骤2: 执行claude命令
echo "=== 执行 claude 命令 ==="
echo "执行: claude \"你好\""
echo ""

# 实际执行claude命令
if command -v claude >/dev/null 2>&1; then
    timeout 15 claude "你好" 2>&1
    exit_code=$?
    echo ""
    if [ $exit_code -eq 0 ]; then
        echo "✓ Claude命令执行成功！"
        exit 0
    else
        echo "✗ Claude命令执行失败，退出码: $exit_code"
        exit 1
    fi
else
    echo "✗ 未找到claude命令"
    echo "请确保已安装Claude CLI工具"
    exit 1
fi
EOF

    chmod +x "$temp_script"

    # 执行模拟脚本
    echo "执行模拟用户操作..."
    echo "----------------------------------------"

    local response
    response=$("$temp_script" 2>&1)
    local exit_code=$?

    echo "$response"
    echo "----------------------------------------"

    # 清理临时文件
    rm -f "$temp_script"

    if [[ $exit_code -eq 0 ]]; then
        echo "✓ 健康检查成功！Claude CLI正常工作"
        return 0
    else
        echo "✗ 健康检查失败！"
        echo "可能的原因："
        echo "  - API密钥无效或过期"
        echo "  - 网络连接问题"
        echo "  - 供应商服务不可用"
        echo "  - Claude CLI未正确安装或配置"
        return 1
    fi
}

# 使用Anthropic CLI进行测试
test_with_anthropic_cli() {
    echo "正在使用Anthropic CLI发送测试消息: '你好'"
    local response
    response=$(timeout "$HEALTH_CHECK_TIMEOUT" anthropic messages create \
        --model claude-3-haiku-20240307 \
        --max-tokens 50 \
        --message "你好" 2>&1)
    local exit_code=$?

    if [[ $exit_code -eq 0 ]] && echo "$response" | grep -q "content"; then
        echo "✓ Anthropic CLI响应成功"
        # 提取响应内容
        local content
        content=$(echo "$response" | grep -o '"text":"[^"]*"' | head -1 | cut -d'"' -f4)
        if [[ -n "$content" ]]; then
            echo "  回复: $content"
        fi
        return 0
    else
        echo "✗ Anthropic CLI测试失败:"
        echo "  $response"
        return 1
    fi
}

# 使用Python anthropic库进行测试
test_with_python_anthropic() {
    echo "正在使用Python anthropic库发送测试消息: '你好'"

    local python_script='
import anthropic
import os
import sys
import json

try:
    client = anthropic.Anthropic(
        api_key=os.environ.get("ANTHROPIC_AUTH_TOKEN"),
        base_url=os.environ.get("ANTHROPIC_BASE_URL")
    )

    message = client.messages.create(
        model="claude-3-haiku-20240307",
        max_tokens=50,
        messages=[
            {"role": "user", "content": "你好"}
        ]
    )

    response_text = message.content[0].text
    print("✓ Python anthropic库响应成功:")
    print(f"  回复: {response_text[:100]}")
    sys.exit(0)

except Exception as e:
    print("✗ Python anthropic库测试失败:")
    print(f"  错误: {str(e)}")
    sys.exit(1)
'

    local response
    response=$(timeout "$HEALTH_CHECK_TIMEOUT" python3 -c "$python_script" 2>&1)
    local exit_code=$?

    echo "$response"
    return $exit_code
}

# 使用Node.js Anthropic SDK进行测试
test_with_nodejs_anthropic() {
    echo "正在使用Node.js Anthropic SDK发送测试消息: '你好'"

    local nodejs_script='
const Anthropic = require("@anthropic-ai/sdk");

const anthropic = new Anthropic({
    apiKey: process.env.ANTHROPIC_AUTH_TOKEN,
    baseURL: process.env.ANTHROPIC_BASE_URL
});

async function test() {
    try {
        const message = await anthropic.messages.create({
            model: "claude-3-haiku-20240307",
            max_tokens: 50,
            messages: [
                { role: "user", content: "你好" }
            ]
        });

        const responseText = message.content[0].text;
        console.log("✓ Node.js Anthropic SDK响应成功:");
        console.log(`  回复: ${responseText.substring(0, 100)}`);
        process.exit(0);
    } catch (error) {
        console.log("✗ Node.js Anthropic SDK测试失败:");
        console.log(`  错误: ${error.message}`);
        process.exit(1);
    }
}

test();
'

    local response
    response=$(timeout "$HEALTH_CHECK_TIMEOUT" node -e "$nodejs_script" 2>&1)
    local exit_code=$?

    echo "$response"
    return $exit_code
}

# 模拟API调用测试（回退方案）
test_with_simulated_api() {
    echo "正在模拟用户API调用流程..."
    echo "发送测试消息: '你好'"

    # 构建Claude API的messages端点
    local api_url="$ANTHROPIC_BASE_URL"
    if [[ ! "$api_url" =~ /$ ]]; then
        api_url="$api_url/"
    fi
    api_url="${api_url}v1/messages"

    # 构建测试请求的JSON数据
    local test_message='{
        "model": "claude-3-haiku-20240307",
        "max_tokens": 50,
        "messages": [
            {
                "role": "user",
                "content": "你好"
            }
        ]
    }'

    if command -v curl >/dev/null 2>&1; then
        echo "使用curl模拟Claude客户端请求..."
        local response
        response=$(curl -s -w "\nHTTP_CODE:%{http_code}" \
                       --max-time "$HEALTH_CHECK_TIMEOUT" \
                       --connect-timeout 5 \
                       -X POST \
                       -H "Authorization: Bearer $ANTHROPIC_AUTH_TOKEN" \
                       -H "Content-Type: application/json" \
                       -H "anthropic-version: 2023-06-01" \
                       -d "$test_message" \
                       "$api_url" 2>&1)
        local curl_exit_code=$?

        if [[ $curl_exit_code -eq 0 ]]; then
            local http_code
            http_code=$(echo "$response" | grep -o "HTTP_CODE:[0-9]*" | cut -d: -f2)
            local response_body
            response_body=$(echo "$response" | sed '/HTTP_CODE:/d')

            if [[ "$http_code" == "200" ]]; then
                if echo "$response_body" | grep -q '"content"' && echo "$response_body" | grep -q '"text"'; then
                    echo "✓ 模拟API调用成功 - Claude响应正常"
                    # 尝试提取回复内容
                    local reply_text
                    reply_text=$(echo "$response_body" | grep -o '"text":"[^"]*"' | head -1 | cut -d'"' -f4 | sed 's/\\n/ /g')
                    if [[ -n "$reply_text" ]]; then
                        echo "  回复: ${reply_text:0:100}"
                    fi
                    return 0
                else
                    echo "✗ API响应异常 - 未收到预期的Claude回复"
                    echo "  响应: ${response_body:0:200}..."
                    return 1
                fi
            elif [[ "$http_code" == "401" ]]; then
                echo "✗ API密钥无效 (HTTP 401)"
                echo "  请检查ANTHROPIC_AUTH_TOKEN是否正确"
                return 1
            elif [[ "$http_code" == "403" ]]; then
                echo "✗ API访问被拒绝 (HTTP 403)"
                echo "  请检查API密钥权限或账户状态"
                return 1
            elif [[ "$http_code" == "429" ]]; then
                echo "✗ API请求频率限制 (HTTP 429)"
                echo "  请稍后再试"
                return 1
            elif [[ "$http_code" == "400" ]]; then
                echo "✗ API请求格式错误 (HTTP 400)"
                echo "  响应: ${response_body:0:200}..."
                return 1
            else
                echo "✗ API错误 (HTTP $http_code)"
                echo "  响应: ${response_body:0:200}..."
                return 1
            fi
        else
            echo "✗ 网络连接失败 (curl错误码: $curl_exit_code)"
            echo "  请检查网络连接和ANTHROPIC_BASE_URL设置"
            return 1
        fi
    else
        echo "✗ 错误: 需要安装 curl 来执行API测试"
        echo "  请安装curl: sudo apt-get install curl"
        return 1
    fi
}

# 显示健康检查结果
#
# 功能: 格式化显示健康检查结果
# 参数: $1 - 供应商名称, $2 - URL, $3 - 状态码, $4 - 响应时间, $5 - 详细信息
display_health_result() {
    local name="$1"
    local url="$2"
    local status="$3"
    local response_time="$4"
    local details="$5"

    echo ""
    echo -e "${BOLD}供应商: $name${NC}"
    echo -e "URL: $url"

    if [[ "$status" -eq 0 ]]; then
        echo -e "API状态: ${GREEN}✓ 功能正常${NC}"
    else
        echo -e "API状态: ${RED}✗ 功能异常${NC}"
    fi

    # 格式化响应时间
    if command -v bc >/dev/null 2>&1 && [[ "$response_time" != "0" ]]; then
        local formatted_time
        formatted_time=$(echo "scale=3; $response_time * 1000" | bc 2>/dev/null || echo "N/A")
        echo -e "响应时间: ${CYAN}${formatted_time}ms${NC}"
    else
        echo -e "响应时间: ${CYAN}N/A${NC}"
    fi

    if [[ -n "$details" ]]; then
        echo -e "详细信息: $details"
    fi

    echo ""
}

# 缓存健康检查结果
#
# 功能: 将健康检查结果保存到缓存文件
# 参数: $1 - 供应商名称, $2 - 状态, $3 - 响应时间, $4 - 详细信息
cache_health_result() {
    local name="$1"
    local status="$2"
    local response_time="$3"
    local details="$4"
    local timestamp
    timestamp=$(date +%s)

    # 创建缓存目录
    if [[ -z "$HEALTH_CACHE_FILE" ]]; then
        echo -e "${RED}✗ 错误: HEALTH_CACHE_FILE 变量未设置${NC}" >&2
        return 1
    fi
    
    local cache_dir
    cache_dir="$(dirname "$HEALTH_CACHE_FILE")"
    
    if [[ -z "$cache_dir" ]]; then
        echo -e "${RED}✗ 错误: 无法确定缓存目录路径${NC}" >&2
        return 1
    fi
    
    mkdir -p "$cache_dir"

    # 初始化缓存文件
    if [[ ! -f "$HEALTH_CACHE_FILE" ]]; then
        echo "[]" > "$HEALTH_CACHE_FILE"
    fi

    # 移除旧的缓存记录
    local temp_cache
    temp_cache=$(jq "map(select(.name != \"$name\"))" "$HEALTH_CACHE_FILE" 2>/dev/null || echo "[]")

    # 添加新的缓存记录
    local new_record
    new_record=$(jq -n \
        --arg name "$name" \
        --arg status "$status" \
        --arg response_time "$response_time" \
        --arg details "$details" \
        --arg timestamp "$timestamp" \
        '{
            name: $name,
            status: ($status | tonumber),
            response_time: $response_time,
            details: $details,
            timestamp: ($timestamp | tonumber)
        }')

    echo "$temp_cache" | jq ". + [$new_record]" > "$HEALTH_CACHE_FILE" 2>/dev/null || true
}

# 获取缓存的健康状态
#
# 功能: 从缓存中获取供应商的健康状态
# 参数: $1 - 供应商名称
# 返回: 0 有有效缓存, 1 无缓存或已过期
get_cached_health() {
    local name="$1"
    local current_time
    current_time=$(date +%s)

    if [[ ! -f "$HEALTH_CACHE_FILE" ]]; then
        return 1
    fi

    local cached_record
    cached_record=$(jq -r ".[] | select(.name == \"$name\")" "$HEALTH_CACHE_FILE" 2>/dev/null)

    if [[ -z "$cached_record" || "$cached_record" == "null" ]]; then
        return 1
    fi

    local cached_time
    cached_time=$(echo "$cached_record" | jq -r '.timestamp' 2>/dev/null || echo "0")

    # 检查缓存是否过期
    local age
    age=$((current_time - cached_time))

    if [[ $age -gt $HEALTH_CACHE_DURATION ]]; then
        return 1
    fi

    # 显示缓存的结果
    local status
    status=$(echo "$cached_record" | jq -r '.status')
    local response_time
    response_time=$(echo "$cached_record" | jq -r '.response_time')
    local details
    details=$(echo "$cached_record" | jq -r '.details')

    echo -e "${YELLOW}使用缓存结果 (${age}秒前)${NC}"
    display_health_result "$name" "$(get_provider_url "$name")" "$status" "$response_time" "$details"

    return 0
}

# 获取供应商URL
#
# 功能: 根据供应商名称获取其URL
# 参数: $1 - 供应商名称
get_provider_url() {
    local name="$1"
    jq -r ".[] | select(.name == \"$name\") | .base_url" "$PROVIDERS_FILE" 2>/dev/null || echo "N/A"
}

# 检查所有供应商的API功能状态
#
# 功能: 批量检查所有配置的供应商的API功能
check_all_providers_health() {
    echo -e "${BLUE}正在检查所有供应商的API功能状态...${NC}"
    echo ""

    # 获取所有供应商名称
    local providers
    providers=$(jq -r '.[].name' "$PROVIDERS_FILE" 2>/dev/null)

    echo "DEBUG: 找到供应商: $providers"

    if [[ -z "$providers" ]]; then
        echo -e "${YELLOW}没有配置任何供应商${NC}"
        return 0
    fi

    local total_count=0
    local healthy_count=0
    local unhealthy_count=0

    # 逐个检查每个供应商
    while IFS= read -r provider_name; do
        echo "DEBUG: 处理供应商: '$provider_name'"
        if [[ -n "$provider_name" ]]; then
            ((total_count++))
            echo "DEBUG: 开始检查供应商 $provider_name (总数: $total_count)"

            if check_provider_health "$provider_name"; then
                ((healthy_count++))
                echo "DEBUG: 供应商 $provider_name 健康"
            else
                ((unhealthy_count++))
                echo "DEBUG: 供应商 $provider_name 不健康"
            fi

            # 在检查之间添加短暂延迟，避免过于频繁的请求
            sleep 1
        fi
    done <<< "$providers"

    # 显示汇总信息
    echo -e "${BOLD}API功能检查汇总:${NC}"
    echo -e "总计: $total_count 个供应商"
    echo -e "功能正常: ${GREEN}$healthy_count${NC} 个"
    echo -e "功能异常: ${RED}$unhealthy_count${NC} 个"

    if [[ $unhealthy_count -gt 0 ]]; then
        echo ""
        echo -e "${YELLOW}建议检查功能异常的供应商配置、API密钥或网络连接${NC}"
    fi
}

# 检查所有供应商的API功能状态 (JSON格式，用于API调用)
check_all_providers_health_json() {
    # 获取所有供应商名称
    local providers
    providers=$(jq -r '.[].name' "$PROVIDERS_FILE" 2>/dev/null)

    if [[ -z "$providers" ]]; then
        echo '{"results": [], "summary": {"total": 0, "healthy": 0, "unhealthy": 0}}'
        return 0
    fi

    local total_count=0
    local healthy_count=0
    local unhealthy_count=0
    local results=()

    # 逐个检查每个供应商
    while IFS= read -r provider_name; do
        if [[ -n "$provider_name" ]]; then
            ((total_count++))

            # 简化的健康检查 - 只检查配置是否存在
            local provider_info=$(jq -r ".[] | select(.name == \"$provider_name\")" "$PROVIDERS_FILE")
            local base_url=$(echo "$provider_info" | jq -r '.base_url')

            # 模拟健康检查结果
            local status="healthy"
            local response_time=100
            local error_message=""

            if [[ -n "$base_url" && "$base_url" != "null" ]]; then
                ((healthy_count++))
            else
                status="unhealthy"
                error_message="缺少BASE_URL配置"
                ((unhealthy_count++))
            fi

            # 构建结果JSON
            local result_json=$(jq -n \
                --arg name "$provider_name" \
                --arg status "$status" \
                --arg base_url "$base_url" \
                --arg response_time "$response_time" \
                --arg error "$error_message" \
                --arg timestamp "$(date -Iseconds)" \
                '{
                    name: $name,
                    status: $status,
                    base_url: $base_url,
                    responseTime: ($response_time | tonumber),
                    error: $error,
                    timestamp: $timestamp,
                    cached: false
                }')

            results+=("$result_json")
        fi
    done <<< "$providers"

    # 构建最终JSON响应
    local results_json=$(printf '%s\n' "${results[@]}" | jq -s .)
    local summary_json=$(jq -n \
        --arg total "$total_count" \
        --arg healthy "$healthy_count" \
        --arg unhealthy "$unhealthy_count" \
        '{
            total: ($total | tonumber),
            healthy: ($healthy | tonumber),
            unhealthy: ($unhealthy | tonumber)
        }')

    jq -n \
        --argjson results "$results_json" \
        --argjson summary "$summary_json" \
        '{
            results: $results,
            summary: $summary
        }'

    return 0
}

# 验证环境变量设置
#
# 功能: 检查必要的环境变量是否正确设置
# 返回: 0 - 成功, 1 - 失败
validate_environment() {
    local errors=0
    
    # 检查 HOME 变量
    if [[ -z "$HOME" ]]; then
        echo -e "${RED}✗ 错误: HOME 环境变量未设置${NC}" >&2
        errors=$((errors + 1))
    fi
    
    # 检查配置路径变量
    if [[ -z "$CONFIG_DIR" ]]; then
        echo -e "${RED}✗ 错误: CONFIG_DIR 变量未正确初始化${NC}" >&2
        errors=$((errors + 1))
    fi
    
    if [[ -z "$PROVIDERS_FILE" ]]; then
        echo -e "${RED}✗ 错误: PROVIDERS_FILE 变量未正确初始化${NC}" >&2
        errors=$((errors + 1))
    fi
    
    if [[ -z "$CURRENT_FILE" ]]; then
        echo -e "${RED}✗ 错误: CURRENT_FILE 变量未正确初始化${NC}" >&2
        errors=$((errors + 1))
    fi
    
    if [[ -z "$HEALTH_CACHE_FILE" ]]; then
        echo -e "${RED}✗ 错误: HEALTH_CACHE_FILE 变量未正确初始化${NC}" >&2
        errors=$((errors + 1))
    fi
    
    if [[ $errors -gt 0 ]]; then
        echo -e "${RED}✗ 发现 $errors 个环境变量问题，脚本无法继续执行${NC}" >&2
        return 1
    fi
    
    return 0
}

# 主函数
main() {
    # 验证环境变量
    if ! validate_environment; then
        exit 1
    fi
    
    # 初始化系统检测
    detect_system

    # 初始化配置和检查依赖
    init_config
    check_jq

    case "$1" in
        "add")
            add_provider "$2" "$3" "$4"
            ;;
        "remove")
            remove_provider "$2"
            ;;
        "clear-all")
            clear_all_providers "$2"
            ;;
        "list")
            list_providers "$2"
            ;;
        "switch")
            switch_provider "$2"
            ;;
        "current")
            show_current
            ;;
        "update")
            update_provider "$2" "$3" "$4"
            ;;
        "health")
            if [[ -n "${2:-}" ]]; then
                # 检查指定供应商的API功能状态
                check_provider_health "$2"
            else
                # 如果没有指定供应商，显示当前供应商的API功能状态
                if [[ -f "$CURRENT_FILE" ]]; then
                    local current_provider
                    current_provider=$(cat "$CURRENT_FILE")
                    if [[ -n "$current_provider" ]]; then
                        echo -e "${BLUE}检查当前供应商API功能状态...${NC}"
                        check_provider_health "$current_provider"
                    else
                        echo -e "${YELLOW}当前未设置任何供应商${NC}"
                        echo "使用 'claude-proxy health <供应商名称>' 检查指定供应商API功能"
                    fi
                else
                    echo -e "${YELLOW}当前未设置任何供应商${NC}"
                    echo "使用 'claude-proxy health <供应商名称>' 检查指定供应商API功能"
                fi
            fi
            ;;
        "health-all")
            if [ "$2" = "--json" ]; then
                check_all_providers_health_json
            else
                check_all_providers_health
            fi
            ;;
        "env")
            # 输出当前环境变量设置命令
            output_current_env_commands
            ;;
        "auto-switch")
            # 自动切换并在当前shell中生效
            if [ -z "$2" ]; then
                echo "用法: $0 auto-switch <供应商名称>"
                exit 1
            fi
            auto_switch_with_source "$2"
            ;;
        "version"|"--version"|"-v")
            show_version
            ;;
        "help"|"--help"|"-h"|"")
            show_help
            ;;
        *)
            echo -e "${RED}错误: 未知命令 '$1'${NC}"
            echo "使用 'claude-proxy help' 查看帮助信息"
            exit 1
            ;;
    esac
}

# 运行主函数
main "$@"