#!/bin/bash

# 验证所有修复后的医案页面

set -e

URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
COOKIE_FILE="/tmp/verify-all-cookie.txt"

# 医案列表
CASES=(
    "医案:2026-02-07-脾胃虚寒腹痛泄泻"
    "医案:2026-02-07-气滞血瘀痛经"
    "医案:2026-02-07-肝郁气滞胁痛"
    "医案:2026-02-07-风寒感冒头痛"
)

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
echo "=== 验证所有修复后的医案页面 ==="
echo ""

total=${#CASES[@]}
valid=0
invalid=0

for title in "${CASES[@]}"; do
    echo "检查: $title"
    
    # 获取页面内容
    RESPONSE=$(curl -s -b "$COOKIE_FILE" \
        "${URL}${API_PATH}?action=query&prop=revisions&titles=${title}&rvprop=content&format=json")
    
    CONTENT=$(echo "$RESPONSE" | jq -r '.query.pages[].revisions[0]["*"] // ""')
    
    if [ -z "$CONTENT" ]; then
        echo "  ❌ 页面不存在或无法访问"
        ((invalid++))
        continue
    fi
    
    echo "  内容长度: ${#CONTENT} 字符"
    
    # 检查关键格式元素
    format_ok=true
    
    if echo "$CONTENT" | grep -q "{{医案信息"; then
        echo "  ✅ 包含信息框开始标记"
    else
        echo "  ❌ 缺少信息框开始标记"
        format_ok=false
    fi
    
    if echo "$CONTENT" | grep -q "|患者 ="; then
        echo "  ✅ 包含患者字段"
    else
        echo "  ❌ 缺少患者字段"
        format_ok=false
    fi
    
    if echo "$CONTENT" | grep -q "|主诉 ="; then
        echo "  ✅ 包含主诉字段"
    else
        echo "  ❌ 缺少主诉字段"
        format_ok=false
    fi
    
    if echo "$CONTENT" | grep -q "\[\[Category:中医医案\]\]"; then
        echo "  ✅ 包含中医医案分类"
    else
        echo "  ❌ 缺少中医医案分类"
        format_ok=false
    fi
    
    if $format_ok; then
        echo "  🎉 格式验证通过"
        ((valid++))
    else
        echo "  ⚠️  格式验证失败"
        ((invalid++))
    fi
    
    echo "  链接: ${URL}/index.php?title=${title// /_}"
    echo ""
done

rm -f "$COOKIE_FILE"

echo "=== 验证结果 ==="
echo "总计: $total"
echo "通过: $valid"
echo "失败: $invalid"
echo ""

if [ $valid -eq $total ]; then
    echo "🎉 所有医案页面格式验证通过！"
    echo ""
    echo "所有医案页面链接:"
    for title in "${CASES[@]}"; do
        echo "  ${URL}/index.php?title=${title// /_}"
    done
elif [ $invalid -gt 0 ]; then
    echo "⚠️  部分医案页面格式有问题，请手动检查"
fi

echo ""
echo "验证完成！"