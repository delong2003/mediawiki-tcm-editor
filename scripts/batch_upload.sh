#!/bin/bash

# 批量上传医案脚本
# 基于已验证成功的工作流程

set -e

# 配置
URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/wiki-batch-cookie-$$.txt"
CASES_DIR="${1:-cases/pending}"

# 清理
cleanup() {
    rm -f "$COOKIE_FILE" 2>/dev/null || true
}
trap cleanup EXIT

# 检查依赖
for cmd in curl jq node; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "错误: 缺少依赖: $cmd"
        exit 1
    fi
done

# 检查目录
if [ ! -d "$CASES_DIR" ]; then
    echo "错误: 医案目录不存在: $CASES_DIR"
    echo "请先创建医案目录: mkdir -p cases/pending"
    echo "或指定目录: $0 /path/to/cases"
    exit 1
fi

# 统计文件
case_files=("$CASES_DIR"/*.json)
if [ ${#case_files[@]} -eq 0 ] || [ ! -f "${case_files[0]}" ]; then
    echo "错误: 目录中没有JSON医案文件: $CASES_DIR"
    exit 1
fi

echo "=== 批量上传中医医案 ==="
echo "站点: $URL"
echo "用户名: $USERNAME"
echo "医案目录: $CASES_DIR"
echo "医案数量: ${#case_files[@]}"
echo ""

# 1. 获取登录token
echo "步骤1: 获取登录token..."
TOKEN_RESPONSE=$(curl -s -c "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=login&format=json")
LOGIN_TOKEN=$(echo "$TOKEN_RESPONSE" | jq -r '.query.tokens.logintoken // empty')

if [ -z "$LOGIN_TOKEN" ] || [ "$LOGIN_TOKEN" = "null" ]; then
    echo "错误: 无法获取登录token"
    exit 1
fi

echo "  ✅ 登录token获取成功"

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
    exit 1
fi

echo "  ✅ 登录成功: $USERNAME"

# 3. 获取CSRF token（先获取一次，后面可以复用）
echo "步骤3: 获取CSRF token..."
CSRF_RESPONSE=$(curl -s -b "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
CSRF_TOKEN=$(echo "$CSRF_RESPONSE" | jq -r '.query.tokens.csrftoken // empty')

if [ -z "$CSRF_TOKEN" ] || [ "$CSRF_TOKEN" = "null" ]; then
    echo "错误: 无法获取CSRF token"
    exit 1
fi

echo "  ✅ CSRF token获取成功"
echo ""

# 4. 处理每个医案
total=${#case_files[@]}
success=0
fail=0
processed=0

echo "步骤4: 批量上传医案..."
echo ""

for case_file in "${case_files[@]}"; do
    [ -f "$case_file" ] || continue
    
    ((processed++))
    
    # 提取医案信息
    base_name=$(basename "$case_file" .json)
    echo "医案 ($processed/$total): $base_name"
    
    # 从JSON提取标题
    title=$(jq -r '.title // empty' "$case_file" 2>/dev/null)
    if [ -z "$title" ]; then
        echo "  ❌ 跳过: JSON文件中缺少title字段"
        ((fail++))
        continue
    fi
    
    echo "  标题: $title"
    
    # 转换为MediaWiki格式
    if [ ! -f "scripts/converter.js" ]; then
        echo "  ❌ 错误: 转换器不存在: scripts/converter.js"
        ((fail++))
        continue
    fi
    
    wikitext=$(node scripts/converter.js medical_case "$case_file" 2>/dev/null)
    if [ -z "$wikitext" ]; then
        echo "  ❌ 错误: 转换失败"
        ((fail++))
        continue
    fi
    
    echo "  ✅ 格式转换成功"
    
    # 上传页面
    echo "  正在上传..."
    EDIT_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" "${URL}${API_PATH}" \
        --data-urlencode "action=edit" \
        --data-urlencode "title=$title" \
        --data-urlencode "text=$wikitext" \
        --data-urlencode "summary=批量上传中医医案" \
        --data-urlencode "token=$CSRF_TOKEN" \
        --data-urlencode "format=json")
    
    EDIT_RESULT=$(echo "$EDIT_RESPONSE" | jq -r '.edit.result // empty')
    
    if [ "$EDIT_RESULT" = "Success" ]; then
        PAGEID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.pageid // empty')
        echo "  ✅ 上传成功！页面ID: $PAGEID"
        ((success++))
        
        # 移动文件到processed目录
        mkdir -p cases/processed
        mv "$case_file" "cases/processed/$(basename "$case_file")"
        echo "  📁 已移动到 processed/"
    else
        REASON=$(echo "$EDIT_RESPONSE" | jq -r '.edit.reason // .error.info // "未知错误"')
        echo "  ❌ 上传失败: $REASON"
        ((fail++))
    fi
    
    echo ""
    
    # 避免请求过快（每秒1个请求）
    if [ $processed -lt $total ]; then
        sleep 1
    fi
done

echo "=== 批量上传完成 ==="
echo "总计: $total"
echo "成功: $success"
echo "失败: $fail"
echo ""

if [ $success -gt 0 ]; then
    echo "✅ 成功上传 $success 个医案到 MediaWiki！"
    echo "医案已移动到: cases/processed/"
fi

if [ $fail -gt 0 ]; then
    echo "⚠️  $fail 个医案上传失败，请检查错误信息"
fi

echo ""
echo "脚本执行完成！"