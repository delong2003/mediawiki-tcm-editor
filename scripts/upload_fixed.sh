#!/bin/bash

# 修复版MediaWiki上传脚本
# 基于已验证成功的手动命令

set -e

# 配置
MEDIAWIKI_URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
MEDIAWIKI_USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
MEDIAWIKI_PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/mediawiki-fixed-cookie-$$.txt"

# 清理函数
cleanup() {
    if [ -f "$COOKIE_FILE" ]; then
        rm -f "$COOKIE_FILE"
        echo "[清理] 已删除cookie文件"
    fi
}

trap cleanup EXIT

# 检查依赖
for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "[错误] 缺少依赖: $cmd"
        exit 1
    fi
done

# 颜色输出
echo_color() {
    local color="$1"
    shift
    case "$color" in
        green) echo -e "\033[0;32m$*\033[0m" ;;
        red) echo -e "\033[0;31m$*\033[0m" ;;
        yellow) echo -e "\033[1;33m$*\033[0m" ;;
        blue) echo -e "\033[0;34m$*\033[0m" ;;
        *) echo "$@" ;;
    esac
}

# 登录函数（使用更简单的方法）
login() {
    echo_color blue "[登录] 开始登录MediaWiki..."
    echo_color blue "[登录] 用户名: $MEDIAWIKI_USERNAME"
    
    # 1. 获取登录token
    echo_color blue "[登录] 获取登录token..."
    local token_response=$(curl -s -c "$COOKIE_FILE" \
        "${MEDIAWIKI_URL}${API_PATH}?action=query&meta=tokens&type=login&format=json")
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
    
    local login_token=$(echo "$token_response" | jq -r '.query.tokens.logintoken // empty')
    
    if [ -z "$login_token" ] || [ "$login_token" = "null" ]; then
        echo_color red "[错误] 无法获取登录token"
        echo_color yellow "[调试] 响应: $token_response"
        exit 1
    fi
    
    echo_color blue "[登录] 获取到token: ${login_token:0:20}..."
    
    # 2. 执行登录
    echo_color blue "[登录] 执行登录请求..."
    local login_response=$(curl -s -X POST -b "$COOKIE_FILE" -c "$COOKIE_FILE" \
        "${MEDIAWIKI_URL}/api.php" \
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
        --data-urlencode "action=login" \
        --data-urlencode "lgname=$MEDIAWIKI_USERNAME" \
        --data-urlencode "lgpassword=$MEDIAWIKI_PASSWORD" \
        --data-urlencode "lgtoken=$login_token" \
        --data-urlencode "format=json")
    
    local login_result=$(echo "$login_response" | jq -r '.login.result // empty')
    
    if [ "$login_result" = "Success" ]; then
        echo_color green "[成功] 登录成功: $MEDIAWIKI_USERNAME"
    else
        echo_color red "[错误] 登录失败"
        echo_color yellow "[调试] 响应: $login_response"
        exit 1
    fi
}

# 获取编辑token
get_edit_token() {
    echo_color blue "[token] 获取编辑token..."
    local token_response=$(curl -s -b "$COOKIE_FILE" \
        "${MEDIAWIKI_URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
    
    local edit_token=$(echo "$token_response" | jq -r '.query.tokens.csrftoken // empty')
    
    if [ -z "$edit_token" ] || [ "$edit_token" = "null" ]; then
        echo_color red "[错误] 无法获取编辑token"
        exit 1
    fi
    
    echo "$edit_token"
}

# 上传页面
upload_page() {
    local title="$1"
    local content="$2"
    local summary="${3:-由MediaWiki Editor技能上传}"
    
    echo_color blue "[上传] 上传页面: $title"
    echo_color blue "[上传] 编辑摘要: $summary"
    
    # 获取编辑token
    local edit_token=$(get_edit_token)
    
    # 执行编辑请求
    local edit_response=$(curl -s -X POST -b "$COOKIE_FILE" \
        "${MEDIAWIKI_URL}/api.php" \
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
        --data-urlencode "action=edit" \
        --data-urlencode "title=$title" \
        --data-urlencode "text=$content" \
        --data-urlencode "summary=$summary" \
        --data-urlencode "token=$edit_token" \
        --data-urlencode "format=json")
    
    local edit_result=$(echo "$edit_response" | jq -r '.edit.result // empty')
    
    if [ "$edit_result" = "Success" ]; then
        echo_color green "[成功] 页面上传成功: $title"
        local pageid=$(echo "$edit_response" | jq -r '.edit.pageid // empty')
        local revid=$(echo "$edit_response" | jq -r '.edit.newrevid // empty')
        echo_color blue "[信息] 页面ID: $pageid, 修订ID: $revid"
        return 0
    else
        echo_color red "[错误] 页面上传失败: $title"
        local reason=$(echo "$edit_response" | jq -r '.edit.reason // .error.info // "未知错误"')
        echo_color yellow "[调试] 原因: $reason"
        return 1
    fi
}

# 测试连接
test_connection() {
    echo_color blue "[测试] 开始测试MediaWiki连接..."
    
    # 测试网络
    if curl -s -I "${MEDIAWIKI_URL}/api.php" >/dev/null 2>&1; then
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
        echo_color green "[成功] 网络连接正常"
    else
        echo_color red "[错误] 无法连接到: ${MEDIAWIKI_URL}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
        exit 1
    fi
    
    # 测试登录
    login
    
    echo_color green "[成功] 连接测试完成！"
    echo ""
    echo "配置信息:"
    echo "  站点: $MEDIAWIKI_URL"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
    echo "  用户名: $MEDIAWIKI_USERNAME"
}

# 批量上传医案
batch_upload() {
    local cases_dir="${1:-cases/pending}"
    
    if [ ! -d "$cases_dir" ]; then
        echo_color red "[错误] 医案目录不存在: $cases_dir"
        exit 1
    fi
    
    echo_color blue "[批量] 开始批量上传医案..."
    echo_color blue "[批量] 目录: $cases_dir"
    
    # 先登录
    login
    
    local count=0
    local success=0
    local fail=0
    
    for case_file in "$cases_dir"/*.json; do
        [ -f "$case_file" ] || continue
        
        ((count++))
        
        # 提取标题
        local title=$(jq -r '.title // empty' "$case_file" 2>/dev/null)
        if [ -z "$title" ]; then
            echo_color yellow "[跳过] 文件无标题: $(basename "$case_file")"
            continue
        fi
        
        echo_color blue "[批量] 处理 ($count): $title"
        
        # 转换为MediaWiki格式
        if [ ! -f "scripts/converter.js" ]; then
            echo_color red "[错误] 转换器不存在: scripts/converter.js"
            exit 1
        fi
        
        local wikitext=$(node scripts/converter.js medical_case "$case_file" 2>/dev/null)
        if [ -z "$wikitext" ]; then
            echo_color red "[错误] 转换失败: $(basename "$case_file")"
            ((fail++))
            continue
        fi
        
        # 上传
        if upload_page "$title" "$wikitext" "批量上传中医医案"; then
            ((success++))
            # 移动文件到processed目录
            mkdir -p cases/processed
            mv "$case_file" "cases/processed/$(basename "$case_file")"
            echo_color green "[成功] 已移动文件到 processed/"
        else
            ((fail++))
        fi
        
        # 避免请求过快
        sleep 1
    done
    
    echo_color blue "[批量] 批量上传完成"
    echo_color blue "[批量] 总计: $count, 成功: $success, 失败: $fail"
}

# 主函数
main() {
    local command="${1:-help}"
    
    case "$command" in
        "test")
            test_connection
            ;;
        "upload")
            if [ $# -lt 3 ]; then
                echo_color red "[用法] $0 upload \"页面标题\" \"页面内容\" [摘要]"
                exit 1
            fi
            login
            upload_page "$2" "$3" "${4:-}"
            ;;
        "batch")
            batch_upload "${2:-cases/pending}"
            ;;
        "help"|*)
            echo_color blue "修复版MediaWiki上传脚本"
            echo ""
            echo_color green "用法: $0 {命令} [参数]"
            echo ""
            echo_color yellow "命令:"
            echo "  test                    测试连接"
            echo "  upload \"标题\" \"内容\" [摘要]   上传单个页面"
            echo "  batch [目录]            批量上传医案"
            echo "  help                    显示帮助"
            echo ""
            echo_color blue "示例:"
            echo "  $0 test"
            echo "  $0 upload \"测试页面\" \"测试内容\""
            echo "  $0 batch cases/pending"
            echo ""
            echo_color yellow "配置:"
            echo "  站点: $MEDIAWIKI_URL"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
            echo "  用户名: $MEDIAWIKI_USERNAME"
            exit 1
            ;;
    esac
}

main "$@"