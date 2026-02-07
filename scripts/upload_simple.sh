#!/bin/bash

# 简化的MediaWiki上传脚本
# 使用已验证的curl命令，避免复杂引号解析问题
# 支持单页面上传和批量上传

# 配置
MEDIAWIKI_URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
MEDIAWIKI_USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
MEDIAWIKI_PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/mediawiki-cookie-$$.txt"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() {
    echo -e "${BLUE}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $*"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $*"
}

error() {
    echo -e "${RED}[ERROR]${NC} $*"
    exit 1
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $*"
}

# 清理函数
cleanup() {
    if [ -f "$COOKIE_FILE" ]; then
        rm -f "$COOKIE_FILE"
        log "已清理cookie文件: $COOKIE_FILE"
    fi
}

# 设置退出时清理
trap cleanup EXIT

# 检查依赖
check_deps() {
    for cmd in curl jq; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            error "缺少依赖: $cmd"
        fi
    done
}

# 获取登录token
get_login_token() {
    log "获取登录token..."
    local response=$(curl -s -c "$COOKIE_FILE" \
        "${MEDIAWIKI_URL}${API_PATH}?action=query&meta=tokens&type=login&format=json")
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
    
    # 调试：输出原始响应
    log "原始token响应（前100字符）: ${response:0:100}..."
    
    # 使用jq提取token，并确保正确处理反斜杠
    local token=$(echo "$response" | jq -r '.query.tokens.logintoken // empty')
    
    if [ -z "$token" ] || [ "$token" = "null" ]; then
        error "无法获取登录token。响应: $response"
    fi
    
    # 记录token长度和内容（调试）
    log "token长度: ${#token}, 前20字符: ${token:0:20}..."
    
    # 检查token是否以反斜杠结尾，如果是，确保它被正确传递
    if [[ "$token" == *"\\" ]]; then
        log "token以反斜杠结尾，进行转义处理"
        # 对于curl的--data-urlencode，反斜杠可能需要转义
        # 但--data-urlencode应该会自动处理
    fi
    
    echo "$token"
}

# 登录MediaWiki
login() {
    log "登录MediaWiki..."
    log "用户名: $MEDIAWIKI_USERNAME"
    
    local token=$(get_login_token)
    
    log "执行登录请求..."
    local response=$(curl -s -X POST -b "$COOKIE_FILE" -c "$COOKIE_FILE" \
        "${MEDIAWIKI_URL}/api.php" \
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
        --data-urlencode "action=login" \
        --data-urlencode "lgname=$MEDIAWIKI_USERNAME" \
        --data-urlencode "lgpassword=$MEDIAWIKI_PASSWORD" \
        --data-urlencode "lgtoken=$token" \
        --data-urlencode "format=json")
    
    # 调试：输出原始响应（前200字符）
    # log "登录响应: ${response:0:200}..."
    
    local result=$(echo "$response" | jq -r '.login.result // empty')
    
    if [ "$result" = "Success" ]; then
        success "登录成功: $MEDIAWIKI_USERNAME"
        local user_id=$(echo "$response" | jq -r '.login.lguserid // empty')
        log "用户ID: $user_id"
    else
        # 尝试获取更详细的错误信息
        local reason=$(echo "$response" | jq -r '.login.reason // .error.info // "未知错误"')
        log "完整响应: $response"
        error "登录失败: $reason"
    fi
}

# 获取编辑token
get_edit_token() {
    log "获取编辑token..."
    local response=$(curl -s -b "$COOKIE_FILE" \
        "${MEDIAWIKI_URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
    
    local token=$(echo "$response" | jq -r '.query.tokens.csrftoken // empty')
    
    if [ -z "$token" ] || [ "$token" = "null" ]; then
        error "无法获取编辑token"
    fi
    
    echo "$token"
}

# 上传单个页面
upload_page() {
    local title="$1"
    local content="$2"
    local summary="${3:-由MediaWiki Editor技能上传}"
    
    log "上传页面: $title"
    log "编辑摘要: $summary"
    
    local token=$(get_edit_token)
    
    # 对内容进行URL编码处理
    # 注意：curl的--data-urlencode会自动编码，但我们需要确保内容格式正确
    local response=$(curl -s -X POST -b "$COOKIE_FILE" \
        "${MEDIAWIKI_URL}/api.php" \
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
        --data-urlencode "action=edit" \
        --data-urlencode "title=$title" \
        --data-urlencode "text=$content" \
        --data-urlencode "summary=$summary" \
        --data-urlencode "token=$token" \
        --data-urlencode "format=json")
    
    local result=$(echo "$response" | jq -r '.edit.result // empty')
    
    if [ "$result" = "Success" ]; then
        local pageid=$(echo "$response" | jq -r '.edit.pageid // empty')
        local revid=$(echo "$response" | jq -r '.edit.newrevid // empty')
        success "页面上传成功: $title"
        log "页面ID: $pageid, 修订ID: $revid"
        echo "success"
    else
        local reason=$(echo "$response" | jq -r '.edit.reason // .error.info // "未知错误"')
        warn "页面上传失败: $reason"
        echo "error"
    fi
}

# 从文件上传
upload_from_file() {
    local title="$1"
    local file_path="$2"
    local summary="${3:-由MediaWiki Editor技能上传}"
    
    if [ ! -f "$file_path" ]; then
        error "文件不存在: $file_path"
    fi
    
    local content=$(cat "$file_path")
    upload_page "$title" "$content" "$summary"
}

# 批量上传医案
batch_upload_cases() {
    local cases_dir="${1:-cases/pending}"
    local summary="${2:-批量上传中医医案}"
    
    if [ ! -d "$cases_dir" ]; then
        error "医案目录不存在: $cases_dir"
    fi
    
    local count=0
    local success_count=0
    local error_count=0
    
    log "开始批量上传医案..."
    log "目录: $cases_dir"
    
    # 先登录
    login
    
    for case_file in "$cases_dir"/*.json; do
        [ -f "$case_file" ] || continue
        
        ((count++))
        
        # 提取页面标题（从JSON文件）
        local title=$(jq -r '.title // empty' "$case_file" 2>/dev/null)
        if [ -z "$title" ]; then
            warn "跳过文件（无标题）: $(basename "$case_file")"
            continue
        fi
        
        log "处理 ($count): $title"
        
        # 转换为MediaWiki格式
        local wikitext=$(node scripts/converter.js medical_case "$case_file" 2>/dev/null)
        if [ -z "$wikitext" ]; then
            warn "转换失败: $(basename "$case_file")"
            ((error_count++))
            continue
        fi
        
        # 上传页面
        local result=$(upload_page "$title" "$wikitext" "$summary")
        
        if [ "$result" = "success" ]; then
            ((success_count++))
            # 移动文件到processed目录
            mkdir -p cases/processed
            mv "$case_file" "cases/processed/$(basename "$case_file")"
        else
            ((error_count++))
        fi
        
        # 避免请求过快
        sleep 1
    done
    
    log "批量上传完成"
    log "总计: $count, 成功: $success_count, 失败: $error_count"
    
    if [ $success_count -gt 0 ]; then
        success "成功上传 $success_count 个医案"
    fi
    
    if [ $error_count -gt 0 ]; then
        warn "$error_count 个医案上传失败"
    fi
}

# 测试连接
test_connection() {
    log "测试MediaWiki连接..."
    
    # 测试网络连通性
    if ! curl -s -I "${MEDIAWIKI_URL}/api.php" >/dev/null 2>&1; then
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
        error "无法连接到: ${MEDIAWIKI_URL}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
    fi
    
    log "网络连接正常"
    
    # 测试登录
    login
    
    success "连接测试成功！"
    echo ""
    echo "配置信息:"
    echo "  站点: $MEDIAWIKI_URL"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
    echo "  用户名: $MEDIAWIKI_USERNAME"
    echo ""
}

# 主函数
main() {
    check_deps
    
    local command="${1:-help}"
    
    case "$command" in
        "test")
            test_connection
            ;;
        "login")
            login
            ;;
        "upload")
            if [ $# -lt 3 ]; then
                error "用法: $0 upload \"页面标题\" \"页面内容\" [摘要]"
            fi
            login
            upload_page "$2" "$3" "${4:-}"
            ;;
        "upload_file")
            if [ $# -lt 3 ]; then
                error "用法: $0 upload_file \"页面标题\" \"文件路径\" [摘要]"
            fi
            login
            upload_from_file "$2" "$3" "${4:-}"
            ;;
        "batch")
            batch_upload_cases "${2:-cases/pending}" "${3:-批量上传中医医案}"
            ;;
        "help"|*)
            echo -e "${BLUE}简化的MediaWiki上传脚本${NC}"
            echo ""
            echo -e "${GREEN}用法: $0 {命令} [参数]${NC}"
            echo ""
            echo -e "${YELLOW}命令:${NC}"
            echo "  test                    测试连接"
            echo "  login                   登录测试"
            echo "  upload \"标题\" \"内容\" [摘要]   上传单个页面"
            echo "  upload_file \"标题\" \"文件\" [摘要] 从文件上传"
            echo "  batch [目录] [摘要]     批量上传医案"
            echo "  help                    显示此帮助"
            echo ""
            echo -e "${BLUE}示例:${NC}"
            echo "  $0 test"
            echo "  $0 upload \"测试页面\" \"这是测试内容\" \"测试\""
            echo "  $0 upload_file \"医案标题\" \"output/wikitext/医案.wiki\""
            echo "  $0 batch cases/pending \"批量导入医案\""
            echo ""
            echo -e "${YELLOW}配置:${NC}"
            echo "  站点: $MEDIAWIKI_URL"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
            echo "  用户名: $MEDIAWIKI_USERNAME"
            exit 1
            ;;
    esac
}

main "$@"