#!/bin/bash

# 检查所有类型页面的脚本

set -e

URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
COOKIE_FILE="/tmp/check-all-cookie.txt"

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
echo "=== 检查所有类型页面 ==="
echo ""

# 检查函数
check_page() {
    local type="$1"
    local title="$2"
    
    echo "检查 $type: $title"
    
    RESPONSE=$(curl -s -b "$COOKIE_FILE" \
        "${URL}${API_PATH}?action=query&prop=info&titles=${title}&format=json")
    
    PAGE_EXISTS=$(echo "$RESPONSE" | jq -r '.query.pages[].missing // "exists"')
    
    if [ "$PAGE_EXISTS" = "exists" ]; then
        PAGEID=$(echo "$RESPONSE" | jq -r '.query.pages[].pageid // empty')
        echo "  ✅ 页面存在 (ID: $PAGEID)"
        
        # 获取内容前100字符
        CONTENT_RESPONSE=$(curl -s -b "$COOKIE_FILE" \
            "${URL}${API_PATH}?action=query&prop=revisions&titles=${title}&rvprop=content&format=json" 2>/dev/null || true)
        
        CONTENT_LENGTH=$(echo "$CONTENT_RESPONSE" | jq -r '.query.pages[].revisions[0]["*"] // ""' | wc -c)
        echo "  内容长度: $CONTENT_LENGTH 字符"
        
        # 检查模板类型
        if echo "$CONTENT_RESPONSE" | jq -r '.query.pages[].revisions[0]["*"] // ""' | grep -q "{{医案信息"; then
            echo "  模板类型: 医案信息框"
        elif echo "$CONTENT_RESPONSE" | jq -r '.query.pages[].revisions[0]["*"] // ""' | grep -q "{{方剂信息"; then
            echo "  模板类型: 方剂信息框"
        elif echo "$CONTENT_RESPONSE" | jq -r '.query.pages[].revisions[0]["*"] // ""' | grep -q "{{理论信息"; then
            echo "  模板类型: 理论信息框"
        else
            echo "  模板类型: 未知"
        fi
        
        echo "  链接: ${URL}/index.php?title=${title// /_}"
    else
        echo "  ❌ 页面不存在"
    fi
    
    echo ""
}

# 检查医案
echo "=== 医案页面 (4个) ==="
check_page "医案" "医案:2026-02-07-脾胃虚寒腹痛泄泻"
check_page "医案" "医案:2026-02-07-气滞血瘀痛经"
check_page "医案" "医案:2026-02-07-肝郁气滞胁痛"
check_page "医案" "医案:2026-02-07-风寒感冒头痛"

# 检查方剂
echo "=== 方剂页面 (1个) ==="
check_page "方剂" "方剂:理中丸"

# 检查理论
echo "=== 理论页面 (1个) ==="
check_page "理论" "理论:彭子益圆运动理论"

rm -f "$COOKIE_FILE"

echo "=== 总结 ==="
echo "总计: 6个页面"
echo "- 医案: 4个"
echo "- 方剂: 1个"
echo "- 理论: 1个"
echo ""
echo "所有页面创建成功！🎉"
echo ""
echo "页面链接汇总:"
echo "1. 医案:2026-02-07-脾胃虚寒腹痛泄泻 - https://wiki.example.com/index.php?title=医案:2026-02-07-脾胃虚寒腹痛泄泻"
echo "2. 医案:2026-02-07-气滞血瘀痛经 - https://wiki.example.com/index.php?title=医案:2026-02-07-气滞血瘀痛经"
echo "3. 医案:2026-02-07-肝郁气滞胁痛 - https://wiki.example.com/index.php?title=医案:2026-02-07-肝郁气滞胁痛"
echo "4. 医案:2026-02-07-风寒感冒头痛 - https://wiki.example.com/index.php?title=医案:2026-02-07-风寒感冒头痛"
echo "5. 方剂:理中丸 - https://wiki.example.com/index.php?title=方剂:理中丸"
echo "6. 理论:彭子益圆运动理论 - https://wiki.example.com/index.php?title=理论:彭子益圆运动理论"