#!/bin/bash

# MediaWiki API 封装脚本
# 使用curl和jq处理MediaWiki API调用

# 配置读取
CONFIG_FILE="${MEDIAWIKI_CONFIG:-$HOME/.mediawiki-config}"

if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
fi

# 环境变量
MEDIAWIKI_URL="${MEDIAWIKI_URL:-}"
MEDIAWIKI_USERNAME="${MEDIAWIKI_USERNAME:-}"
MEDIAWIKI_PASSWORD="${MEDIAWIKI_PASSWORD:-}"
MEDIAWIKI_API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"

API_URL="${MEDIAWIKI_URL}${MEDIAWIKI_API_PATH}"

# 日志函数
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >&2
}

error() {
    log "错误: $*"
    exit 1
}

# 检查依赖
check_deps() {
    command -v curl >/dev/null 2>&1 || error "需要curl命令"
    command -v jq >/dev/null 2>&1 || error "需要jq命令"
}

# 获取登录token
get_login_token() {
    local response=$(curl -s -G "$API_URL" \
        --data-urlencode "action=query" \
        --data-urlencode "meta=tokens" \
        --data-urlencode "type=login" \
        --data-urlencode "format=json")
    
    echo "$response" | jq -r '.query.tokens.logintoken'
}

# 登录MediaWiki
login() {
    local token=$(get_login_token)
    
    if [ -z "$token" ] || [ "$token" = "null" ]; then
        error "无法获取登录token"
    fi
    
    local response=$(curl -s -X POST "$API_URL" \
        --data-urlencode "action=login" \
        --data-urlencode "lgname=$MEDIAWIKI_USERNAME" \
        --data-urlencode "lgpassword=$MEDIAWIKI_PASSWORD" \
        --data-urlencode "lgtoken=$token" \
        --data-urlencode "format=json")
    
    local result=$(echo "$response" | jq -r '.login.result')
    
    if [ "$result" = "Success" ]; then
        log "登录成功: $MEDIAWIKI_USERNAME"
        # 获取cookie
        echo "$response" | jq -r '.login.lguserid,.login.lgusername,.login.lgtoken' | tr '\n' ' '
    else
        error "登录失败: $(echo "$response" | jq -r '.login.reason')"
    fi
}

# 获取编辑token
get_edit_token() {
    local response=$(curl -s -G "$API_URL" \
        --data-urlencode "action=query" \
        --data-urlencode "meta=tokens" \
        --data-urlencode "format=json")
    
    echo "$response" | jq -r '.query.tokens.csrftoken'
}

# 获取页面内容
get_page() {
    local title="$1"
    
    local response=$(curl -s -G "$API_URL" \
        --data-urlencode "action=query" \
        --data-urlencode "prop=revisions" \
        --data-urlencode "titles=$title" \
        --data-urlencode "rvprop=content" \
        --data-urlencode "format=json")
    
    echo "$response" | jq -r '.query.pages[].revisions[0]["*"] // empty'
}

# 创建/编辑页面
edit_page() {
    local title="$1"
    local content="$2"
    local summary="${3:-由MediaWiki Editor技能更新}"
    
    local token=$(get_edit_token)
    
    if [ -z "$token" ] || [ "$token" = "null" ]; then
        error "无法获取编辑token"
    fi
    
    local response=$(curl -s -X POST "$API_URL" \
        --data-urlencode "action=edit" \
        --data-urlencode "title=$title" \
        --data-urlencode "text=$content" \
        --data-urlencode "summary=$summary" \
        --data-urlencode "token=$token" \
        --data-urlencode "format=json")
    
    local result=$(echo "$response" | jq -r '.edit.result')
    
    if [ "$result" = "Success" ]; then
        log "页面编辑成功: $title"
        echo "success"
    else
        log "页面编辑失败: $(echo "$response" | jq -r '.edit.reason // .error.info')"
        echo "error"
    fi
}

# 搜索页面
search_pages() {
    local query="$1"
    local limit="${2:-10}"
    
    local response=$(curl -s -G "$API_URL" \
        --data-urlencode "action=query" \
        --data-urlencode "list=search" \
        --data-urlencode "srsearch=$query" \
        --data-urlencode "srlimit=$limit" \
        --data-urlencode "format=json")
    
    echo "$response" | jq -r '.query.search[] | "\(.title) (\(.wordcount)字)"'
}

# 获取页面分类
get_page_categories() {
    local title="$1"
    
    local response=$(curl -s -G "$API_URL" \
        --data-urlencode "action=query" \
        --data-urlencode "prop=categories" \
        --data-urlencode "titles=$title" \
        --data-urlencode "cllimit=50" \
        --data-urlencode "format=json")
    
    echo "$response" | jq -r '.query.pages[].categories[]?.title // empty' | sed 's/^Category://'
}

# 主函数
main() {
    check_deps
    
    if [ -z "$MEDIAWIKI_URL" ] || [ -z "$MEDIAWIKI_USERNAME" ] || [ -z "$MEDIAWIKI_PASSWORD" ]; then
        error "请设置MEDIAWIKI_URL、MEDIAWIKI_USERNAME和MEDIAWIKI_PASSWORD环境变量"
    fi
    
    case "${1:-}" in
        "login")
            login
            ;;
        "get_page")
            if [ -z "$2" ]; then
                error "需要页面标题参数"
            fi
            get_page "$2"
            ;;
        "edit_page")
            if [ -z "$2" ] || [ -z "$3" ]; then
                error "需要页面标题和内容参数"
            fi
            edit_page "$2" "$3" "${4:-}"
            ;;
        "search")
            if [ -z "$2" ]; then
                error "需要搜索查询参数"
            fi
            search_pages "$2" "${3:-}"
            ;;
        "categories")
            if [ -z "$2" ]; then
                error "需要页面标题参数"
            fi
            get_page_categories "$2"
            ;;
        "test")
            log "测试连接..."
            login
            log "连接测试成功"
            ;;
        *)
            echo "用法: $0 {login|get_page|edit_page|search|categories|test}"
            echo ""
            echo "命令:"
            echo "  login                   登录MediaWiki"
            echo "  get_page <标题>         获取页面内容"
            echo "  edit_page <标题> <内容> [摘要]  编辑页面"
            echo "  search <查询> [数量]     搜索页面"
            echo "  categories <标题>       获取页面分类"
            echo "  test                    测试连接"
            exit 1
            ;;
    esac
}

main "$@"