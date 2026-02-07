#!/bin/bash

# 检查修复后的页面内容

set -e

URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
COOKIE_FILE="/tmp/check-fixed-cookie.txt"

# 登录
echo "登录获取会话..."
TOKEN_RESPONSE=$(curl -s -c "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=login&format=json")
LOGIN_TOKEN=$(echo "$TOKEN_RESPONSE" | jq -r '.query.tokens.logintoken // empty')

curl -s -X POST -b "$COOKIE_FILE" -c "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=login" \
    --data-urlencode "lgname=$MEDIAWIKI_USERNAME" \
    --data-urlencode "lgpassword=$MEDIAWIKI_PASSWORD" \
    --data-urlencode "lgtoken=$LOGIN_TOKEN" \
    --data-urlencode "format=json" > /dev/null

echo ""
echo "=== 检查修复后的医案页面 ==="
echo ""

# 检查页面
TITLE="医案:2026-02-07-脾胃虚寒腹痛泄泻"
RESPONSE=$(curl -s -b "$COOKIE_FILE" \
    "${URL}${API_PATH}?action=query&prop=revisions&titles=${TITLE}&rvprop=content&format=json")

CONTENT=$(echo "$RESPONSE" | jq -r '.query.pages[].revisions[0]["*"] // ""')

echo "页面标题: $TITLE"
echo "内容长度: ${#CONTENT} 字符"
echo ""

echo "=== 格式验证 ==="
echo ""

# 检查信息框开始标记
if echo "$CONTENT" | grep -q "{{医案信息"; then
    echo "✅ 包含信息框开始标记: {{医案信息"
else
    echo "❌ 缺少信息框开始标记"
fi

# 检查患者字段
if echo "$CONTENT" | grep -q "|患者 ="; then
    PATIENT_FIELD=$(echo "$CONTENT" | grep -o "|患者 = [^|]*" | head -1)
    echo "✅ 包含患者字段: $PATIENT_FIELD"
else
    echo "❌ 缺少患者字段"
fi

# 检查主诉字段
if echo "$CONTENT" | grep -q "|主诉 ="; then
    CHIEF_COMPLAINT=$(echo "$CONTENT" | grep -o "|主诉 = [^|]*" | head -1)
    echo "✅ 包含主诉字段: $CHIEF_COMPLAINT"
else
    echo "❌ 缺少主诉字段"
fi

# 检查处方字段
if echo "$CONTENT" | grep -q "|处方 ="; then
    PRESCRIPTION=$(echo "$CONTENT" | grep -o "|处方 = [^|]*" | head -1)
    echo "✅ 包含处方字段: $PRESCRIPTION"
else
    echo "❌ 缺少处方字段"
fi

echo ""
echo "=== 信息框内容（前20行）==="
echo ""
echo "$CONTENT" | grep -A 20 "{{医案信息" | head -20

echo ""
echo "=== 分类标签 ==="
echo ""
echo "$CONTENT" | grep "\[\[Category:"

rm -f "$COOKIE_FILE"

echo ""
echo "检查完成！"