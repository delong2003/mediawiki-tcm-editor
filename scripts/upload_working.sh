#!/bin/bash

# 工作版上传脚本
# 基于已验证成功的手动命令

set -e

# 配置
URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/wiki-cookie-$$.txt"

# 清理
cleanup() {
    rm -f "$COOKIE_FILE" 2>/dev/null || true
}
trap cleanup EXIT

# 检查依赖
for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "错误: 缺少依赖: $cmd"
        exit 1
    fi
done

echo "=== MediaWiki上传脚本 (工作版) ==="
echo "站点: $URL"
echo "用户名: $USERNAME"
echo ""

# 1. 获取登录token
echo "步骤1: 获取登录token..."
TOKEN_RESPONSE=$(curl -s -c "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=login&format=json")
LOGIN_TOKEN=$(echo "$TOKEN_RESPONSE" | jq -r '.query.tokens.logintoken // empty')

if [ -z "$LOGIN_TOKEN" ] || [ "$LOGIN_TOKEN" = "null" ]; then
    echo "错误: 无法获取登录token"
    echo "响应: $TOKEN_RESPONSE"
    exit 1
fi

echo "  登录token获取成功"

# 2. 登录
echo "步骤2: 登录..."
LOGIN_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" -c "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=login" \
    --data-urlencode "lgname=$USERNAME" \
    --data-urlencode "lgpassword=$PASSWORD" \
    --data-urlencode "lgtoken=$LOGIN_TOKEN" \
    --data-urlencode "format=json")

LOGIN_RESULT=$(echo "$LOGIN_RESPONSE" | jq -r '.login.result // empty')

if [ "$LOGIN_RESULT" != "Success" ]; then
    echo "错误: 登录失败"
    echo "响应: $LOGIN_RESPONSE"
    exit 1
fi

echo "  登录成功: $USERNAME"

# 3. 获取CSRF token
echo "步骤3: 获取CSRF token..."
CSRF_RESPONSE=$(curl -s -b "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
CSRF_TOKEN=$(echo "$CSRF_RESPONSE" | jq -r '.query.tokens.csrftoken // empty')

if [ -z "$CSRF_TOKEN" ] || [ "$CSRF_TOKEN" = "null" ]; then
    echo "错误: 无法获取CSRF token"
    echo "响应: $CSRF_RESPONSE"
    exit 1
fi

echo "  CSRF token获取成功"

# 4. 上传页面
if [ $# -eq 0 ]; then
    # 如果没有参数，使用默认测试页面
    TITLE="测试页面-脚本工作版"
    CONTENT="这是一个通过工作版脚本上传的测试页面。\n\n上传时间: $(date)"
    SUMMARY="脚本测试上传"
else
    if [ $# -lt 2 ]; then
        echo "用法: $0 \"页面标题\" \"页面内容\" [编辑摘要]"
        echo "  或: $0 （使用默认测试页面）"
        exit 1
    fi
    TITLE="$1"
    CONTENT="$2"
    SUMMARY="${3:-由脚本上传}"
fi

echo "步骤4: 上传页面..."
echo "  标题: $TITLE"
echo "  摘要: $SUMMARY"

EDIT_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=edit" \
    --data-urlencode "title=$TITLE" \
    --data-urlencode "text=$CONTENT" \
    --data-urlencode "summary=$SUMMARY" \
    --data-urlencode "token=$CSRF_TOKEN" \
    --data-urlencode "format=json")

EDIT_RESULT=$(echo "$EDIT_RESPONSE" | jq -r '.edit.result // empty')

if [ "$EDIT_RESULT" = "Success" ]; then
    PAGEID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.pageid // empty')
    REVID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.newrevid // empty')
    echo "✅ 页面上传成功！"
    echo "   页面ID: $PAGEID"
    echo "   修订ID: $REVID"
    echo ""
    echo "页面链接: ${URL}/index.php?title=$(echo "$TITLE" | sed 's/ /_/g')"
else
    echo "❌ 页面上传失败"
    REASON=$(echo "$EDIT_RESPONSE" | jq -r '.edit.reason // .error.info // "未知错误"')
    echo "   原因: $REASON"
    echo "   响应: $EDIT_RESPONSE"
    exit 1
fi

echo ""
echo "脚本执行完成！"