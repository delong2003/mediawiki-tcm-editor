#!/bin/bash

# 创建新医案脚本
# 用法: ./create_new_case.sh "医案标题"

set -e

# 检查参数
if [ -z "$1" ]; then
    echo "用法: $0 \"医案标题\""
    echo ""
    echo "示例:"
    echo "  $0 \"气郁久痢元阳下陷\""
    echo "  $0 \"脾胃虚寒腹痛泄泻\""
    exit 1
fi

# 配置
TEMPLATE_FILE="templates/medical_case_template.json"
PENDING_DIR="cases/pending"
DATE=$(date +%Y-%m-%d)

# 创建目录
mkdir -p "$PENDING_DIR"
mkdir -p "templates"

# 检查模板文件
if [ ! -f "$TEMPLATE_FILE" ]; then
    echo "错误: 模板文件不存在: $TEMPLATE_FILE"
    echo "请确保 templates/medical_case_template.json 存在"
    exit 1
fi

# 清理标题，生成文件名
CASE_TITLE="$1"
FILENAME_TITLE=$(echo "$CASE_TITLE" | \
    tr '[:upper:]' '[:lower:]' | \
    tr -cd '[:alnum:]\u4e00-\u9fff-_' | \
    tr ' ' '-' | \
    sed 's/--*/-/g' | \
    sed 's/^-//' | \
    sed 's/-$//')

if [ -z "$FILENAME_TITLE" ]; then
    FILENAME_TITLE="untitled"
fi

FILENAME="${DATE}-${FILENAME_TITLE}.json"
FILEPATH="$PENDING_DIR/$FILENAME"

# 检查文件是否已存在
if [ -f "$FILEPATH" ]; then
    echo "警告: 文件已存在: $FILEPATH"
    read -p "是否覆盖? (y/N): " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        # 生成新文件名
        COUNTER=1
        while [ -f "$PENDING_DIR/${DATE}-${FILENAME_TITLE}-${COUNTER}.json" ]; do
            ((COUNTER++))
        done
        FILENAME="${DATE}-${FILENAME_TITLE}-${COUNTER}.json"
        FILEPATH="$PENDING_DIR/$FILENAME"
    fi
fi

# 复制模板
cp "$TEMPLATE_FILE" "$FILEPATH"

# 更新模板内容
PAGE_TITLE="医案:${DATE}-${CASE_TITLE}"

# 使用jq更新字段
if command -v jq >/dev/null 2>&1; then
    # 使用jq更新JSON
    jq \
        --arg title "$PAGE_TITLE" \
        --arg date "$DATE" \
        '.title = $title | .date = $date' \
        "$FILEPATH" > "${FILEPATH}.tmp" && mv "${FILEPATH}.tmp" "$FILEPATH"
    
    echo "✓ 已更新标题和日期"
else
    # 使用sed简单替换（如果jq不可用）
    sed -i "s/医案:YYYY-MM-DD-简要描述/$PAGE_TITLE/g" "$FILEPATH"
    sed -i "s/YYYY-MM-DD/$DATE/g" "$FILEPATH"
    echo "⚠️  jq不可用，使用sed简单替换"
fi

# 验证JSON格式
if command -v python3 >/dev/null 2>&1; then
    if python3 -m json.tool "$FILEPATH" > /dev/null 2>&1; then
        echo "✓ JSON格式验证通过"
    else
        echo "⚠️  JSON格式验证失败，请手动检查文件"
    fi
fi

echo ""
echo "=========================================="
echo "新医案创建成功！"
echo "=========================================="
echo "文件名: $FILENAME"
echo "文件路径: $FILEPATH"
echo "页面标题: $PAGE_TITLE"
echo ""
echo "下一步:"
echo "1. 编辑文件填写医案内容:"
echo "   nano \"$FILEPATH\""
echo "   # 或使用其他文本编辑器"
echo ""
echo "2. 验证数据完整性:"
echo "   ./scripts/validate_case.sh \"$FILEPATH\""
echo ""
echo "3. 测试转换:"
echo "   node scripts/converter.js medical_case \"$FILEPATH\""
echo ""
echo "4. 批量处理时，将此文件移动到 cases/processed/"
echo "=========================================="