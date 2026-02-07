#!/bin/bash

# 修复理论页面格式

set -e

# 配置
URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/fix-theory-cookie-$$.txt"

# 清理
cleanup() {
    rm -f "$COOKIE_FILE" 2>/dev/null || true
}
trap cleanup EXIT

# 检查参数
if [ $# -lt 2 ]; then
    echo "用法: $0 \"理论标题\" \"理论JSON文件\""
    exit 1
fi

TITLE="$1"
THEORY_FILE="$2"

# 检查文件
if [ ! -f "$THEORY_FILE" ]; then
    echo "错误: 理论文件不存在: $THEORY_FILE"
    exit 1
fi

# 检查依赖
for cmd in curl jq node; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "错误: 缺少依赖: $cmd"
        exit 1
    fi
done

echo "=== 修复理论页面格式 ==="
echo "标题: $TITLE"
echo ""

# 1. 转换为MediaWiki格式（修复版）
echo "1. 转换为修复版格式..."
WIKITEXT=$(node scripts/converter.js theory "$THEORY_FILE" 2>/dev/null)

if [ -z "$WIKITEXT" ]; then
    echo "错误: 转换失败"
    exit 1
fi

echo "  内容长度: ${#WIKITEXT} 字符"

# 验证格式
if echo "$WIKITEXT" | grep -q "{{理论信息"; then
    echo "  ✅ 包含信息框开始标记"
else
    echo "  ❌ 缺少信息框开始标记"
    exit 1
fi

# 检查列表格式（应该使用#而不是\n）
if echo "$WIKITEXT" | grep -q "\\\\n"; then
    echo "  ⚠️  包含未处理的\\\\n字符"
else
    echo "  ✅ 无未处理的\\\\n字符"
fi

# 统计行数和空行
TOTAL_LINES=$(echo "$WIKITEXT" | wc -l)
EMPTY_LINES=$(echo "$WIKITEXT" | grep -c '^$')
echo "  行数统计: $TOTAL_LINES 行 (空行: $EMPTY_LINES)"

# 2. 登录
echo ""
echo "2. 登录..."
TOKEN_RESPONSE=$(curl -s -c "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=login&format=json")
LOGIN_TOKEN=$(echo "$TOKEN_RESPONSE" | jq -r '.query.tokens.logintoken // empty')

if [ -z "$LOGIN_TOKEN" ]; then
    echo "错误: 无法获取登录token"
    exit 1
fi

LOGIN_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" -c "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=login" \
    --data-urlencode "lgname=$USERNAME" \
    --data-urlencode "lgpassword=$PASSWORD" \
    --data-urlencode "lgtoken=$LOGIN_TOKEN" \
    --data-urlencode "format=json")

LOGIN_RESULT=$(echo "$LOGIN_RESPONSE" | jq -r '.login.result // empty')

if [ "$LOGIN_RESULT" != "Success" ]; then
    echo "错误: 登录失败"
    exit 1
fi

echo "  ✅ 登录成功"

# 3. 获取CSRF token
echo ""
echo "3. 获取CSRF token..."
CSRF_RESPONSE=$(curl -s -b "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
CSRF_TOKEN=$(echo "$CSRF_RESPONSE" | jq -r '.query.tokens.csrftoken // empty')

if [ -z "$CSRF_TOKEN" ]; then
    echo "错误: 无法获取CSRF token"
    exit 1
fi

echo "  ✅ CSRF token获取成功"

# 4. 上传修复后的页面
echo ""
echo "4. 上传修复后的页面..."
echo "  标题: $TITLE"
echo "  摘要: 修复理论页面格式（减少空行，优化列表）"

EDIT_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=edit" \
    --data-urlencode "title=$TITLE" \
    --data-urlencode "text=$WIKITEXT" \
    --data-urlencode "summary=修复理论页面格式（减少空行，优化列表）" \
    --data-urlencode "token=$CSRF_TOKEN" \
    --data-urlencode "format=json")

EDIT_RESULT=$(echo "$EDIT_RESPONSE" | jq -r '.edit.result // empty')

if [ "$EDIT_RESULT" = "Success" ]; then
    PAGEID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.pageid // empty')
    REVID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.newrevid // empty')
    echo "  ✅ 页面修复成功！"
    echo "    页面ID: $PAGEID"
    echo "    修订ID: $REVID"
    echo ""
    echo "链接: ${URL}/index.php?title=$(echo "$TITLE" | sed 's/ /_/g')"
    
    # 保存修复后的内容到文件（用于验证）
    echo "$WIKITEXT" > "/tmp/$(basename "$THEORY_FILE" .json)-修复版.wiki"
    echo "  💾 修复版内容已保存到: /tmp/$(basename "$THEORY_FILE" .json)-修复版.wiki"
else
    echo "  ❌ 页面修复失败"
    REASON=$(echo "$EDIT_RESPONSE" | jq -r '.edit.reason // .error.info // "未知错误"')
    echo "    原因: $REASON"
    exit 1
fi

echo ""
echo "✅ 理论页面修复完成！"