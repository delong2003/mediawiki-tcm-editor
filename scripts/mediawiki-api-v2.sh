#!/bin/bash

# MediaWiki API 封装脚本 v2.0
# 增强版：更好的错误处理、超时控制、网络诊断
# 用户名更新为：OpenClaw

# 配置读取
CONFIG_FILE="${MEDIAWIKI_CONFIG:-$HOME/.mediawiki-config}"

if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
fi

# 环境变量（用户名已更新为 OpenClaw）
MEDIAWIKI_URL="${MEDIAWIKI_URL:-}"
MEDIAWIKI_USERNAME="${MEDIAWIKI_USERNAME:-your_username}"  # 默认用户名
MEDIAWIKI_PASSWORD="${MEDIAWIKI_PASSWORD:-}"
MEDIAWIKI_API_PATH="${MEDIAWIKI_API_PATH:-/api.php}"
MEDIAWIKI_TIMEOUT="${MEDIAWIKI_TIMEOUT:-30}"  # 默认30秒超时

API_URL="${MEDIAWIKI_URL}${MEDIAWIKI_API_PATH}"

# Cookie文件路径（用于维护会话）
COOKIE_FILE="${MEDIAWIKI_COOKIE_FILE:-/tmp/mediawiki-cookie-$$.txt}"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 日志函数
log() {
    echo -e "${BLUE}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $*" >&2
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $*" >&2
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $*" >&2
}

error() {
    echo -e "${RED}[ERROR]${NC} $*" >&2
    cleanup_cookies
    exit 1
}

# 清理cookie文件
cleanup_cookies() {
    if [ -f "$COOKIE_FILE" ]; then
        rm -f "$COOKIE_FILE"
        log "已清理cookie文件: $COOKIE_FILE"
    fi
}

# 设置退出时清理
trap cleanup_cookies EXIT

# 网络诊断
network_diagnosis() {
    log "开始网络诊断..."
    
    # 检查域名解析
    local domain=$(echo "$MEDIAWIKI_URL" | sed -n 's|https*://\([^/]*\).*|\1|p')
    if [ -n "$domain" ]; then
        log "检查域名解析: $domain"
        if host "$domain" >/dev/null 2>&1; then
            success "域名解析正常"
        else
            warn "域名解析失败，可能是内部网络地址"
        fi
    fi
    
    # 检查网络连通性
    log "测试网络连通性..."
    if timeout 5 curl -I -s "$MEDIAWIKI_URL" >/dev/null 2>&1; then
        success "网络连通正常"
        return 0
    else
        warn "网络连通失败"
        
        # 提供诊断建议
        echo ""
        echo "=== 网络诊断建议 ==="
        echo "1. 站点可能是内部网络: $MEDIAWIKI_URL"
        echo "2. 需要在能访问该网络的机器上运行此脚本"
        echo "3. 或者配置网络代理/隧道"
        echo ""
        echo "当前配置:"
        echo "  URL: $MEDIAWIKI_URL"
        echo "  用户名: $MEDIAWIKI_USERNAME"
        echo "  API路径: $MEDIAWIKI_API_PATH"
        return 1
    fi
}

# 检查依赖
check_deps() {
    local missing_deps=()
    
    for cmd in curl jq; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing_deps+=("$cmd")
        fi
    done
    
    if [ ${#missing_deps[@]} -gt 0 ]; then
        error "缺少依赖: ${missing_deps[*]}"
    fi
}

# 安全的API调用
safe_api_call() {
    local method="$1"
    local url="$2"
    local data="$3"
    local description="$4"
    
    log "执行API调用: $description"
    
    # 构建curl命令数组
    local curl_args=(-s --cookie-jar "$COOKIE_FILE" --cookie "$COOKIE_FILE" --max-time "$MEDIAWIKI_TIMEOUT")
    
    if [ "$method" = "POST" ]; then
        # 将$data字符串转换为数组
        local data_array
        eval "data_array=($data)"
        local response=$(curl "${curl_args[@]}" -X POST "$url" "${data_array[@]}")
    else
        # GET请求使用-G选项
        local data_array
        eval "data_array=($data)"
        local response=$(curl "${curl_args[@]}" -G "$url" "${data_array[@]}")
    fi
    
    if [ $? -ne 0 ]; then
        warn "API调用超时或失败: $description"
        echo "network_error"
        return 1
    fi
    
    # 检查API错误
    local error_info=$(echo "$response" | jq -r '.error.info // empty')
    if [ -n "$error_info" ]; then
        warn "API返回错误: $error_info"
        echo "$response"
        return 1
    fi
    
    echo "$response"
    return 0
}

# 获取登录token
get_login_token() {
    local response=$(safe_api_call "GET" "$API_URL" \
        "--data-urlencode \"action=query\" \
         --data-urlencode \"meta=tokens\" \
         --data-urlencode \"type=login\" \
         --data-urlencode \"format=json\"" \
        "获取登录token")
    
    if [ "$response" = "network_error" ]; then
        echo ""
        return 1
    fi
    
    echo "$response" | jq -r '.query.tokens.logintoken // empty'
}

# 登录MediaWiki
login() {
    log "尝试登录 MediaWiki..."
    log "用户名: $MEDIAWIKI_USERNAME"
    log "站点: $MEDIAWIKI_URL"
    
    local token=$(get_login_token)
    
    if [ -z "$token" ] || [ "$token" = "null" ]; then
        error "无法获取登录token"
    fi
    
    local response=$(safe_api_call "POST" "$API_URL" \
        "--data-urlencode \"action=login\" \
         --data-urlencode \"lgname=$MEDIAWIKI_USERNAME\" \
         --data-urlencode \"lgpassword=$MEDIAWIKI_PASSWORD\" \
         --data-urlencode \"lgtoken=$token\" \
         --data-urlencode \"format=json\"" \
        "用户登录")
    
    if [ "$response" = "network_error" ]; then
        error "网络错误，无法登录"
    fi
    
    local result=$(echo "$response" | jq -r '.login.result // empty')
    
    if [ "$result" = "Success" ]; then
        success "登录成功: $MEDIAWIKI_USERNAME"
        # 返回用户信息
        echo "$response" | jq -r '.login.lguserid,.login.lgusername,.login.lgtoken' | tr '\n' ' '
    else
        local reason=$(echo "$response" | jq -r '.login.reason // "未知错误"')
        error "登录失败: $reason"
    fi
}

# 获取编辑token
get_edit_token() {
    local response=$(safe_api_call "GET" "$API_URL" \
        "--data-urlencode \"action=query\" \
         --data-urlencode \"meta=tokens\" \
         --data-urlencode \"format=json\"" \
        "获取编辑token")
    
    if [ "$response" = "network_error" ]; then
        echo ""
        return 1
    fi
    
    echo "$response" | jq -r '.query.tokens.csrftoken // empty'
}

# 获取页面内容
get_page() {
    local title="$1"
    
    log "获取页面: $title"
    
    local response=$(safe_api_call "GET" "$API_URL" \
        "--data-urlencode \"action=query\" \
         --data-urlencode \"prop=revisions\" \
         --data-urlencode \"titles=$title\" \
         --data-urlencode \"rvprop=content\" \
         --data-urlencode \"format=json\"" \
        "获取页面内容")
    
    if [ "$response" = "network_error" ]; then
        echo ""
        return 1
    fi
    
    local content=$(echo "$response" | jq -r '.query.pages[].revisions[0]["*"] // empty')
    
    if [ -n "$content" ]; then
        success "获取页面成功: $title"
        echo "$content"
    else
        warn "页面不存在或为空: $title"
        echo ""
    fi
}

# 创建/编辑页面
edit_page() {
    local title="$1"
    local content="$2"
    local summary="${3:-由MediaWiki Editor技能更新}"
    
    log "编辑页面: $title"
    log "编辑摘要: $summary"
    
    local token=$(get_edit_token)
    
    if [ -z "$token" ] || [ "$token" = "null" ]; then
        error "无法获取编辑token"
    fi
    
    # 对内容进行URL编码（简化处理）
    local encoded_content=$(echo "$content" | sed 's/"/\\"/g')
    
    local response=$(safe_api_call "POST" "$API_URL" \
        "--data-urlencode \"action=edit\" \
         --data-urlencode \"title=$title\" \
         --data-urlencode \"text=$encoded_content\" \
         --data-urlencode \"summary=$summary\" \
         --data-urlencode \"token=$token\" \
         --data-urlencode \"format=json\"" \
        "编辑页面")
    
    if [ "$response" = "network_error" ]; then
        error "网络错误，无法编辑页面"
    fi
    
    local result=$(echo "$response" | jq -r '.edit.result // empty')
    
    if [ "$result" = "Success" ]; then
        success "页面编辑成功: $title"
        echo "success"
    else
        local reason=$(echo "$response" | jq -r '.edit.reason // .error.info // "未知错误"')
        warn "页面编辑失败: $reason"
        echo "error"
    fi
}

# 搜索页面
search_pages() {
    local query="$1"
    local limit="${2:-10}"
    
    log "搜索页面: $query"
    
    local response=$(safe_api_call "GET" "$API_URL" \
        "--data-urlencode \"action=query\" \
         --data-urlencode \"list=search\" \
         --data-urlencode \"srsearch=$query\" \
         --data-urlencode \"srlimit=$limit\" \
         --data-urlencode \"format=json\"" \
        "搜索页面")
    
    if [ "$response" = "network_error" ]; then
        echo ""
        return 1
    fi
    
    local results=$(echo "$response" | jq -r '.query.search[] | "\(.title) (\(.wordcount)字)" // empty')
    
    if [ -n "$results" ]; then
        success "搜索到 $(echo "$results" | wc -l) 个结果"
        echo "$results"
    else
        echo "未找到相关页面"
    fi
}

# 获取页面分类
get_page_categories() {
    local title="$1"
    
    log "获取页面分类: $title"
    
    local response=$(safe_api_call "GET" "$API_URL" \
        "--data-urlencode \"action=query\" \
         --data-urlencode \"prop=categories\" \
         --data-urlencode \"titles=$title\" \
         --data-urlencode \"cllimit=50\" \
         --data-urlencode \"format=json\"" \
        "获取页面分类")
    
    if [ "$response" = "network_error" ]; then
        echo ""
        return 1
    fi
    
    local categories=$(echo "$response" | jq -r '.query.pages[].categories[]?.title // empty' | sed 's/^Category://')
    
    if [ -n "$categories" ]; then
        success "找到 $(echo "$categories" | wc -l) 个分类"
        echo "$categories"
    else
        echo "页面无分类"
    fi
}

# 创建示例配置
create_sample_config() {
    local config_file="${1:-$HOME/.mediawiki-config}"
    
    cat > "$config_file" << EOF
# MediaWiki 配置示例
# 用户名已更新为 OpenClaw

MEDIAWIKI_URL="https://chsoc.com/mediawiki"
MEDIAWIKI_USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
MEDIAWIKI_PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
MEDIAWIKI_API_PATH="/w/api.php"
MEDIAWIKI_TIMEOUT="30"

# 可选配置
# MEDIAWIKI_PROXY="http://proxy.example.com:8080"
# MEDIAWIKI_CA_BUNDLE="/path/to/ca-bundle.crt"
EOF
    
    success "已创建示例配置文件: $config_file"
    echo "请编辑此文件以更新您的配置"
}

# 主函数
main() {
    check_deps
    
    # 显示版本信息
    echo -e "${BLUE}MediaWiki Editor技能 v2.0${NC}"
    echo -e "${BLUE}用户名: ${MEDIAWIKI_USERNAME:-未设置}${NC}"
    echo ""
    
    if [ -z "$MEDIAWIKI_URL" ] || [ -z "$MEDIAWIKI_PASSWORD" ]; then
        warn "缺少必要配置"
        echo "请设置以下环境变量:"
        echo "  export MEDIAWIKI_URL=\"https://wiki.example.com\""
        echo "  export MEDIAWIKI_PASSWORD=\"your_password\""
        echo ""
        echo "或使用配置文件:"
        echo "  $0 create_config"
        echo ""
        echo "当前用户名: $MEDIAWIKI_USERNAME"
        exit 1
    fi
    
    case "${1:-}" in
        "login")
            network_diagnosis
            login
            ;;
        "get_page")
            if [ -z "$2" ]; then
                error "需要页面标题参数"
            fi
            network_diagnosis
            get_page "$2"
            ;;
        "edit_page")
            if [ -z "$2" ] || [ -z "$3" ]; then
                error "需要页面标题和内容参数"
            fi
            network_diagnosis
            edit_page "$2" "$3" "${4:-}"
            ;;
        "search")
            if [ -z "$2" ]; then
                error "需要搜索查询参数"
            fi
            network_diagnosis
            search_pages "$2" "${3:-}"
            ;;
        "categories")
            if [ -z "$2" ]; then
                error "需要页面标题参数"
            fi
            network_diagnosis
            get_page_categories "$2"
            ;;
        "diagnose")
            network_diagnosis
            ;;
        "create_config")
            create_sample_config "$2"
            ;;
        "test")
            log "开始连接测试..."
            network_diagnosis
            if login >/dev/null 2>&1; then
                success "连接测试成功！"
                echo ""
                echo "配置信息:"
                echo "  站点: $MEDIAWIKI_URL"
                echo "  用户名: $MEDIAWIKI_USERNAME"
                echo "  API路径: $MEDIAWIKI_API_PATH"
            else
                error "连接测试失败"
            fi
            ;;
        *)
            echo -e "${BLUE}用法: $0 {command} [options]${NC}"
            echo ""
            echo -e "${GREEN}命令:${NC}"
            echo "  login                   登录MediaWiki"
            echo "  get_page <标题>         获取页面内容"
            echo "  edit_page <标题> <内容> [摘要]  编辑页面"
            echo "  search <查询> [数量]     搜索页面"
            echo "  categories <标题>       获取页面分类"
            echo "  diagnose                网络诊断"
            echo "  create_config [文件]    创建示例配置文件"
            echo "  test                    完整连接测试"
            echo ""
            echo -e "${YELLOW}配置说明:${NC}"
            echo "  默认用户名: your_username"
            echo "  请确保在能访问目标网络的环境中运行此脚本"
            echo ""
            echo -e "${BLUE}示例:${NC}"
            echo "  $0 test"
            echo "  $0 edit_page \"测试页面\" \"这是一个测试内容\" \"测试编辑\""
            exit 1
            ;;
    esac
}

main "$@"