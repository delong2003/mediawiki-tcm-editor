#!/bin/bash

# 简单修复方剂页面

set -e

URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
USER="${MEDIAWIKI_USERNAME:-your_username}"
PASS="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE="/tmp/prescription-fix-cookie-$$.txt"
TITLE="方剂:理中丸"
FILE="examples/prescription_example.json"

echo "修复方剂页面: $TITLE"
echo ""

# 转换
echo "1. 转换格式..."
WIKI=$(node scripts/converter.js prescription "$FILE" 2>/dev/null)
if [ -z "$WIKI" ]; then
    echo "转换失败"
    exit 1
fi
echo "  长度: ${#WIKI} 字符"

# 登录
echo ""
echo "2. 登录..."
TOKEN_RESP=$(curl -s -c "$COOKIE" "${URL}${API_PATH}?action=query&meta=tokens&type=login&format=json")
LOGIN_TOK=$(echo "$TOKEN_RESP" | jq -r '.query.tokens.logintoken // empty')

curl -s -X POST -b "$COOKIE" -c "$COOKIE" "${URL}${API_PATH}" \
    --data-urlencode "action=login" \
    --data-urlencode "lgname=$USER" \
    --data-urlencode "lgpassword=$PASS" \
    --data-urlencode "lgtoken=$LOGIN_TOK" \
    --data-urlencode "format=json" > /dev/null

# CSRF token
CSRF_RESP=$(curl -s -b "$COOKIE" "${URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
CSRF_TOK=$(echo "$CSRF_RESP" | jq -r '.query.tokens.csrftoken // empty')

# 上传
echo ""
echo "3. 上传修复版..."
RESP=$(curl -s -X POST -b "$COOKIE" "${URL}${API_PATH}" \
    --data-urlencode "action=edit" \
    --data-urlencode "title=$TITLE" \
    --data-urlencode "text=$WIKI" \
    --data-urlencode "summary=修复方剂页面格式（减少空行，优化列表）" \
    --data-urlencode "token=$CSRF_TOK" \
    --data-urlencode "format=json")

RESULT=$(echo "$RESP" | jq -r '.edit.result // empty')
if [ "$RESULT" = "Success" ]; then
    REVID=$(echo "$RESP" | jq -r '.edit.newrevid // empty')
    echo "  ✅ 修复成功！修订ID: $REVID"
    echo "  链接: ${URL}/index.php?title=方剂:理中丸"
else
    echo "  ❌ 修复失败"
    echo "$RESP" | jq .
    exit 1
fi

rm -f "$COOKIE"
echo ""
echo "✅ 完成！"