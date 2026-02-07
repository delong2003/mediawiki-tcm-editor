#!/bin/bash

# 修复版医案上传脚本
# 使用修复后的模板格式

set -e

# 配置
URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/wiki-fixed-upload-cookie-$$.txt"

# 清理
cleanup() {
    rm -f "$COOKIE_FILE" 2>/dev/null || true
}
trap cleanup EXIT

# 检查参数
if [ $# -lt 2 ]; then
    echo "用法: $0 \"医案标题\" \"医案JSON文件\""
    echo ""
    echo "示例:"
    echo "  $0 \"医案:2026-02-07-脾胃虚寒腹痛泄泻\" cases/processed/2026-02-07-脾胃虚寒腹痛泄泻_real.json"
    exit 1
fi

TITLE="$1"
CASE_FILE="$2"

# 检查文件
if [ ! -f "$CASE_FILE" ]; then
    echo "错误: 医案文件不存在: $CASE_FILE"
    exit 1
fi

# 检查依赖
for cmd in curl jq node; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "错误: 缺少依赖: $cmd"
        exit 1
    fi
done

echo "=== 修复版医案上传 ==="
echo "站点: $URL"
echo "用户名: $USERNAME"
echo "医案标题: $TITLE"
echo "医案文件: $CASE_FILE"
echo ""

# 1. 转换为MediaWiki格式（使用修复后的模板）
echo "步骤1: 转换为MediaWiki格式（修复版）..."
WIKITEXT=$(node scripts/converter.js medical_case "$CASE_FILE" 2>/dev/null)

if [ -z "$WIKITEXT" ]; then
    echo "错误: 转换失败"
    exit 1
fi

# 验证格式是否正确
echo "  ✅ 转换成功，内容长度: ${#WIKITEXT} 字符"
echo "  🔍 格式验证:"
if [[ "$WIKITEXT" =~ \{\{医案信息 ]]; then
    echo "  ✅ 包含信息框开始标记: {{医案信息"
else
    echo "  ❌ 缺少信息框开始标记"
    exit 1
fi

if [[ "$WIKITEXT" =~ \|患者 = ]]; then
    echo "  ✅ 包含患者字段"
else
    echo "  ❌ 缺少患者字段"
    exit 1
fi

# 2. 获取登录token
echo "步骤2: 获取登录token..."
TOKEN_RESPONSE=$(curl -s -c "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=login&format=json")
LOGIN_TOKEN=$(echo "$TOKEN_RESPONSE" | jq -r '.query.tokens.logintoken // empty')

if [ -z "$LOGIN_TOKEN" ] || [ "$LOGIN_TOKEN" = "null" ]; then
    echo "错误: 无法获取登录token"
    exit 1
fi

echo "  ✅ 登录token获取成功"

# 3. 登录
echo "步骤3: 登录..."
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

echo "  ✅ 登录成功: $USERNAME"

# 4. 获取CSRF token
echo "步骤4: 获取CSRF token..."
CSRF_RESPONSE=$(curl -s -b "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
CSRF_TOKEN=$(echo "$CSRF_RESPONSE" | jq -r '.query.tokens.csrftoken // empty')

if [ -z "$CSRF_TOKEN" ] || [ "$CSRF_TOKEN" = "null" ]; then
    echo "错误: 无法获取CSRF token"
    exit 1
fi

echo "  ✅ CSRF token获取成功"

# 5. 上传修复后的医案页面
echo "步骤5: 上传修复后的医案页面..."
echo "  标题: $TITLE"
echo "  摘要: 修复医案页面格式（添加完整信息框）"

EDIT_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=edit" \
    --data-urlencode "title=$TITLE" \
    --data-urlencode "text=$WIKITEXT" \
    --data-urlencode "summary=修复医案页面格式（添加完整信息框）" \
    --data-urlencode "token=$CSRF_TOKEN" \
    --data-urlencode "format=json")

EDIT_RESULT=$(echo "$EDIT_RESPONSE" | jq -r '.edit.result // empty')

if [ "$EDIT_RESULT" = "Success" ]; then
    PAGEID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.pageid // empty')
    REVID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.newrevid // empty')
    echo "  ✅ 医案修复成功！"
    echo "    页面ID: $PAGEID"
    echo "    修订ID: $REVID"
    echo ""
    echo "医案链接: ${URL}/index.php?title=$(echo "$TITLE" | sed 's/ /_/g')"
    
    # 保存修复后的内容到文件（用于验证）
    echo "$WIKITEXT" > "/tmp/$(basename "$CASE_FILE" .json)-修复版.wiki"
    echo "  💾 修复版内容已保存到: /tmp/$(basename "$CASE_FILE" .json)-修复版.wiki"
else
    echo "  ❌ 医案修复失败"
    REASON=$(echo "$EDIT_RESPONSE" | jq -r '.edit.reason // .error.info // "未知错误"')
    echo "    原因: $REASON"
    exit 1
fi

echo ""
echo "✅ 医案页面格式修复完成！"