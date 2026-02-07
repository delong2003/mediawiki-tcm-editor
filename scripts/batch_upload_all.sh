#!/bin/bash

# 批量上传所有医案和方剂

set -e

echo "=== 批量上传彭子益圆运动理论内容 ==="
echo "开始时间: $(date)"
echo ""

# 文件列表：医案
MEDICAL_CASES=(
    "cases/pending/2026-02-08-肝郁脾虚泄泻.json"
    "cases/pending/2026-02-08-肺肾阴虚咳嗽.json"
    "cases/pending/2026-02-08-心肾不交失眠.json"
)

# 文件列表：方剂
PRESCRIPTIONS=(
    "cases/pending/逍遥散-圆运动分析.json"
    "cases/pending/麦门冬汤-圆运动分析.json"
    "cases/pending/交泰丸-圆运动分析.json"
)

total_medical=${#MEDICAL_CASES[@]}
total_prescription=${#PRESCRIPTIONS[@]}
total_files=$((total_medical + total_prescription))

echo "总计上传: $total_files 个文件"
echo "- 医案: $total_medical 个"
echo "- 方剂: $total_prescription 个"
echo ""

# 检查所有文件是否存在
echo "=== 检查文件 ==="
for file in "${MEDICAL_CASES[@]}" "${PRESCRIPTIONS[@]}"; do
    if [ ! -f "$file" ]; then
        echo "❌ 文件不存在: $file"
        exit 1
    fi
    echo "✅ $file"
done

echo ""
echo "=== 开始上传 ==="
echo ""

success_count=0
fail_count=0

# 上传医案
if [ $total_medical -gt 0 ]; then
    echo "--- 上传医案 ($total_medical 个) ---"
    
    for case_file in "${MEDICAL_CASES[@]}"; do
        echo ""
        echo "上传医案: $(basename "$case_file")"
        
        # 从JSON提取标题
        title=$(jq -r '.title // empty' "$case_file" 2>/dev/null)
        if [ -z "$title" ]; then
            echo "  ❌ 错误: 无法提取标题"
            ((fail_count++))
            continue
        fi
        
        echo "  标题: $title"
        
        # 使用医案上传脚本
        if ./scripts/upload_medical_case.sh "$title" "$case_file" 2>/dev/null; then
            echo "  ✅ 上传成功"
            ((success_count++))
        else
            echo "  ❌ 上传失败"
            ((fail_count++))
        fi
        
        # 短暂延迟，避免请求过载
        if [ $total_medical -gt 1 ]; then
            sleep 3
        fi
    done
fi

# 上传方剂
if [ $total_prescription -gt 0 ]; then
    echo ""
    echo "--- 上传方剂 ($total_prescription 个) ---"
    
    for prescription_file in "${PRESCRIPTIONS[@]}"; do
        echo ""
        echo "上传方剂: $(basename "$prescription_file")"
        
        # 从JSON提取标题
        title=$(jq -r '.title // empty' "$prescription_file" 2>/dev/null)
        if [ -z "$title" ]; then
            echo "  ❌ 错误: 无法提取标题"
            ((fail_count++))
            continue
        fi
        
        echo "  标题: $title"
        
        # 使用方剂上传脚本
        if ./scripts/upload_prescription.sh "$title" "$prescription_file" 2>/dev/null; then
            echo "  ✅ 上传成功"
            ((success_count++))
        else
            echo "  ❌ 上传失败"
            ((fail_count++))
        fi
        
        # 短暂延迟，避免请求过载
        if [ $total_prescription -gt 1 ]; then
            sleep 3
        fi
    done
fi

echo ""
echo "=== 上传完成 ==="
echo "完成时间: $(date)"
echo ""
echo "📊 上传结果:"
echo "  总计: $total_files"
echo "  成功: $success_count"
echo "  失败: $fail_count"
echo ""

if [ $fail_count -eq 0 ]; then
    echo "🎉 所有内容上传成功！"
    echo ""
    echo "页面链接汇总:"
    echo "医案:"
    for case_file in "${MEDICAL_CASES[@]}"; do
        title=$(jq -r '.title // empty' "$case_file" 2>/dev/null)
        if [ -n "$title" ]; then
            echo "  - https://wiki.example.com/index.php?title=$(echo "$title" | sed 's/ /_/g')"
        fi
    done
    echo "方剂:"
    for prescription_file in "${PRESCRIPTIONS[@]}"; do
        title=$(jq -r '.title // empty' "$prescription_file" 2>/dev/null)
        if [ -n "$title" ]; then
            echo "  - https://wiki.example.com/index.php?title=$(echo "$title" | sed 's/ /_/g')"
        fi
    done
elif [ $success_count -eq 0 ]; then
    echo "❌ 所有上传都失败了，请检查网络连接和配置。"
else
    echo "⚠️  部分上传失败，请检查失败的文件。"
fi

echo ""
echo "批量上传完成！"