#!/bin/bash

# 批量修复所有医案页面

set -e

echo "=== 批量修复医案页面格式 ==="
echo ""

# 医案文件列表
CASE_FILES=(
    "cases/processed/2026-02-07-脾胃虚寒腹痛泄泻_real.json"
    "cases/processed/2026-02-07-气滞血瘀痛经.json"
    "cases/processed/2026-02-07-肝郁气滞胁痛.json"
    "cases/processed/2026-02-07-风寒感冒头痛.json"
)

total=${#CASE_FILES[@]}
fixed=0
failed=0

echo "发现 $total 个医案需要修复"
echo ""

for case_file in "${CASE_FILES[@]}"; do
    if [ ! -f "$case_file" ]; then
        echo "❌ 文件不存在: $case_file"
        ((failed++))
        continue
    fi
    
    # 提取标题
    title=$(jq -r '.title // empty' "$case_file" 2>/dev/null)
    if [ -z "$title" ]; then
        echo "❌ 文件缺少标题: $(basename "$case_file")"
        ((failed++))
        continue
    fi
    
    echo "修复医案: $title"
    echo "文件: $(basename "$case_file")"
    
    # 使用修复脚本
    if ./scripts/fix_medical_case.sh "$title" "$case_file" 2>/dev/null; then
        echo "✅ 修复成功"
        ((fixed++))
    else
        echo "❌ 修复失败"
        ((failed++))
    fi
    
    echo ""
    
    # 避免请求过快
    sleep 2
done

echo "=== 修复完成 ==="
echo "总计: $total"
echo "成功: $fixed"
echo "失败: $failed"
echo ""

if [ $fixed -eq $total ]; then
    echo "🎉 所有医案页面修复成功！"
elif [ $failed -gt 0 ]; then
    echo "⚠️  部分医案修复失败，请检查日志"
fi