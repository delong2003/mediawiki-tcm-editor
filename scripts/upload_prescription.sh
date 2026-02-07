#!/bin/bash

# 上传单个方剂脚本
# 用法: ./upload_prescription.sh "方剂标题" "方剂JSON文件"

set -e

# 配置 - 从环境变量读取，或使用默认值
URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"

# 检查是否使用默认值（提示用户配置）
if [ "$URL" = "https://wiki.example.com" ] || [ "$USERNAME" = "your_username" ] || [ "$PASSWORD" = "your_password" ]; then
    echo "⚠️  警告: 使用默认配置，请设置环境变量或编辑配置文件"
    echo "   1. 复制 config/mediawiki-config-template.sh 为 config/mediawiki-config.sh"
    echo "   2. 填写您的wiki站点凭据"
    echo "   3. source config/mediawiki-config.sh"
    echo ""
fi

COOKIE_FILE="/tmp/wiki-prescription-upload-cookie-$$.txt"

# 清理
cleanup() {
    rm -f "$COOKIE_FILE" 2>/dev/null || true
}
trap cleanup EXIT

# 检查参数
if [ $# -lt 2 ]; then
    echo "用法: $0 \"方剂标题\" \"方剂JSON文件\""
    echo ""
    echo "示例:"
    echo "  $0 \"方剂:逍遥散\" cases/pending/逍遥散-圆运动分析.json"
    exit 1
fi

TITLE="$1"
PRESCRIPTION_FILE="$2"

# 检查文件
if [ ! -f "$PRESCRIPTION_FILE" ]; then
    echo "错误: 方剂文件不存在: $PRESCRIPTION_FILE"
    exit 1
fi

# 检查依赖
for cmd in curl jq node; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "错误: 缺少依赖: $cmd"
        exit 1
    fi
done

echo "=== 上传方剂页面 ==="
echo "站点: $URL"
echo "用户名: $USERNAME"
echo "方剂标题: $TITLE"
echo "方剂文件: $PRESCRIPTION_FILE"
echo ""

# 1. 转换为MediaWiki格式
echo "步骤1: 转换为MediaWiki格式..."
WIKITEXT=$(node scripts/converter.js prescription "$PRESCRIPTION_FILE" 2>/dev/null)

if [ -z "$WIKITEXT" ]; then
    echo "错误: 转换失败"
    exit 1
fi

echo "  内容长度: ${#WIKITEXT} 字符"

# 验证格式
if echo "$WIKITEXT" | grep -q "{{方剂信息"; then
    echo "  ✅ 包含信息框开始标记"
else
    echo "  ❌ 缺少信息框开始标记"
    exit 1
fi

# 2. 登录
echo ""
echo "步骤2: 登录..."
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
echo "步骤3: 获取CSRF token..."
CSRF_RESPONSE=$(curl -s -b "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
CSRF_TOKEN=$(echo "$CSRF_RESPONSE" | jq -r '.query.tokens.csrftoken // empty')

if [ -z "$CSRF_TOKEN" ]; then
    echo "错误: 无法获取CSRF token"
    exit 1
fi

echo "  ✅ CSRF token获取成功"

# 4. 上传方剂页面
echo ""
echo "步骤4: 上传方剂页面..."
echo "  标题: $TITLE"
echo "  摘要: 基于彭子益圆运动理论的方剂解析"

EDIT_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=edit" \
    --data-urlencode "title=$TITLE" \
    --data-urlencode "text=$WIKITEXT" \
    --data-urlencode "summary=基于彭子益圆运动理论的方剂解析" \
    --data-urlencode "token=$CSRF_TOKEN" \
    --data-urlencode "format=json")

EDIT_RESULT=$(echo "$EDIT_RESPONSE" | jq -r '.edit.result // empty')

if [ "$EDIT_RESULT" = "Success" ]; then
    PAGEID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.pageid // empty')
    REVID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.newrevid // empty')
    echo "  ✅ 方剂上传成功！"
    echo "    页面ID: $PAGEID"
    echo "    修订ID: $REVID"
    echo ""
    echo "方剂链接: ${URL}/index.php?title=$(echo "$TITLE" | sed 's/ /_/g')"
    
    # 移动文件到processed目录
    PROCESSED_DIR="cases/processed"
    mkdir -p "$PROCESSED_DIR"
    mv "$PRESCRIPTION_FILE" "$PROCESSED_DIR/"
    echo "  📁 文件已移动到: $PROCESSED_DIR/$(basename "$PRESCRIPTION_FILE")"
else
    echo "  ❌ 方剂上传失败"
    REASON=$(echo "$EDIT_RESPONSE" | jq -r '.edit.reason // .error.info // "未知错误"')
    echo "    原因: $REASON"
    exit 1
fi

echo ""
echo "✅ 方剂页面上传完成！"