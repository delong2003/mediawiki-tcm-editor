#!/bin/bash

# 验证已上传医案页面的脚本
# 检查页面是否存在，内容是否完整

set -e

# 配置
URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/wiki-verify-cookie-$$.txt"

# 要验证的医案页面
CASES=(
    "医案:2026-02-07-脾胃虚寒腹痛泄泻"
    "医案:2026-02-07-气滞血瘀痛经"
    "医案:2026-02-07-肝郁气滞胁痛"
    "医案:2026-02-07-风寒感冒头痛"
)

# 清理
cleanup() {
    rm -f "$COOKIE_FILE" 2>/dev/null || true
}
trap cleanup EXIT

echo "=== 验证医案页面 ==="
echo "站点: $URL"
echo "用户名: $USERNAME"
echo "医案数量: ${#CASES[@]}"
echo ""

# 检查依赖
for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "错误: 缺少依赖: $cmd"
        exit 1
    fi
done

# 登录获取cookie
echo "步骤1: 登录获取会话..."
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
echo ""

# 验证每个页面
total=${#CASES[@]}
existing=0
missing=0

echo "步骤2: 验证页面..."
echo ""

for case_title in "${CASES[@]}"; do
    echo "医案: $case_title"
    
    # 检查页面是否存在
    PAGE_RESPONSE=$(curl -s -b "$COOKIE_FILE" \
        "${URL}${API_PATH}?action=query&prop=info&titles=${case_title}&format=json")
    
    PAGE_EXISTS=$(echo "$PAGE_RESPONSE" | jq -r '.query.pages[].missing // empty')
    
    if [ -z "$PAGE_EXISTS" ]; then
        PAGEID=$(echo "$PAGE_RESPONSE" | jq -r '.query.pages[].pageid // empty')
        echo "  ✅ 页面存在 (ID: $PAGEID)"
        
        # 获取页面内容前200字符（调试）
        CONTENT_RESPONSE=$(curl -s -b "$COOKIE_FILE" \
            "${URL}${API_PATH}?action=query&prop=revisions&titles=${case_title}&rvprop=content&format=json" 2>/dev/null || true)
        
        CONTENT_LENGTH=$(echo "$CONTENT_RESPONSE" | jq -r '.query.pages[].revisions[0]["*"] // ""' | wc -c)
        
        if [ $CONTENT_LENGTH -gt 100 ]; then
            echo "  ✅ 内容完整 ($CONTENT_LENGTH 字符)"
            
            # 检查关键内容
            CONTENT=$(echo "$CONTENT_RESPONSE" | jq -r '.query.pages[].revisions[0]["*"] // ""' | head -100)
            
            # 检查是否包含医案信息框
            if echo "$CONTENT" | grep -q "{{医案信息"; then
                echo "  ✅ 包含医案信息框模板"
            else
                echo "  ⚠️  可能缺少信息框模板"
            fi
            
            # 检查是否包含分类
            if echo "$CONTENT" | grep -q "\[\[Category:"; then
                echo "  ✅ 包含分类标签"
            else
                echo "  ⚠️  可能缺少分类标签"
            fi
        else
            echo "  ⚠️  内容可能过短"
        fi
        
        ((existing++))
    else
        echo "  ❌ 页面不存在"
        ((missing++))
    fi
    
    echo "  链接: ${URL}/index.php?title=${case_title// /_}"
    echo ""
done

echo "=== 验证结果 ==="
echo "总计: $total"
echo "存在: $existing"
echo "缺失: $missing"
echo ""

if [ $existing -eq $total ]; then
    echo "✅ 所有医案页面验证成功！"
    echo ""
    echo "所有页面链接:"
    for case_title in "${CASES[@]}"; do
        echo "  ${URL}/index.php?title=${case_title// /_}"
    done
elif [ $missing -gt 0 ]; then
    echo "⚠️  部分页面可能存在问题"
    echo "请手动检查缺失的页面"
fi

echo ""
echo "脚本执行完成！"