#!/bin/bash

# 清理脚本：移除所有硬编码的敏感信息
# 用法: ./cleanup_sensitive_data.sh [--dry-run]

set -e

DRY_RUN=false
if [ "$1" = "--dry-run" ]; then
    DRY_RUN=true
    echo "⚠️  干运行模式：只显示更改，不实际修改"
fi

# 要清理的脚本文件列表
SCRIPTS=(
    "scripts/batch_upload_all.sh"
    "scripts/batch_upload.sh"
    "scripts/check_all_pages.sh"
    "scripts/check_fixed_page.sh"
    "scripts/fix_medical_case.sh"
    "scripts/fix_prescription_simple.sh"
    "scripts/fix_theory_page.sh"
    "scripts/fix_theory_simple.sh"
    "scripts/test_upload_prescription.sh"
    "scripts/test_upload_theory.sh"
    "scripts/upload_fixed_medical_case.sh"
    "scripts/upload_fixed.sh"
    "scripts/upload_simple.sh"
    "scripts/upload_working.sh"
    "scripts/verify_all_fixed.sh"
    "scripts/verify_pages.sh"
    "scripts/mediawiki-api.sh"
    "scripts/mediawiki-api-v2.sh"
)

# 需要清理的其他文件
OTHER_FILES=(
    "README.md"
    "INTERNAL_NETWORK_GUIDE.md"
    "DATA_PREPARATION_GUIDE.md"
)

echo "=== 清理敏感信息 ==="
echo "脚本数量: ${#SCRIPTS[@]}"
echo "其他文件: ${#OTHER_FILES[@]}"
echo ""

# 函数：安全替换文件内容
safe_replace() {
    local file="$1"
    local pattern="$2"
    local replacement="$3"
    
    if [ ! -f "$file" ]; then
        echo "❌ 文件不存在: $file"
        return 1
    fi
    
    if $DRY_RUN; then
        echo "📄 $file:"
        echo "  模式: $pattern"
        echo "  替换: $replacement"
        if grep -F -q "$pattern" "$file" 2>/dev/null; then
            echo "  ✅ 找到匹配项"
        else
            echo "  ⚠️  未找到匹配项"
        fi
    else
        # 备份原始文件
        cp "$file" "${file}.bak.$(date +%s)"
        
        # 执行替换
        sed -i "s|$pattern|$replacement|g" "$file"
        
        # 检查是否实际更改
        if ! grep -F -q "$pattern" "$file" 2>/dev/null; then
            echo "  ✅ 替换成功"
        else
            echo "  ⚠️  可能有未替换的内容"
        fi
    fi
}

# 1. 清理脚本中的硬编码凭据
echo "--- 清理脚本文件 ---"
for script in "${SCRIPTS[@]}"; do
    if [ ! -f "$script" ]; then
        echo "❌ 脚本不存在: $script"
        continue
    fi
    
    echo "📝 处理: $script"
    
    # 保存原始文件信息
    original_lines=$(wc -l < "$script")
    
    # 替换硬编码URL（多种模式）
    # 模式1: URL="https://wiki.chsoc.com"
    safe_replace "$script" 'URL="https://wiki.chsoc.com"' 'URL="${MEDIAWIKI_URL:-https://wiki.example.com}"'
    
    # 模式2: MEDIAWIKI_URL="https://wiki.chsoc.com"
    safe_replace "$script" 'MEDIAWIKI_URL="https://wiki.chsoc.com"' 'MEDIAWIKI_URL="${MEDIAWIKI_URL:-https://wiki.example.com}"'
    
    # 模式3: URL='https://wiki.chsoc.com'
    safe_replace "$script" "URL='https://wiki.chsoc.com'" "URL='\${MEDIAWIKI_URL:-https://wiki.example.com}'"
    
    # 替换硬编码用户名
    # 模式1: USERNAME="OpenClaw"
    safe_replace "$script" 'USERNAME="OpenClaw"' 'USERNAME="${MEDIAWIKI_USERNAME:-your_username}"'
    
    # 模式2: MEDIAWIKI_USERNAME="OpenClaw"
    safe_replace "$script" 'MEDIAWIKI_USERNAME="OpenClaw"' 'MEDIAWIKI_USERNAME="${MEDIAWIKI_USERNAME:-your_username}"'
    
    # 模式3: lgname=OpenClaw (不带引号的模式)
    safe_replace "$script" 'lgname=OpenClaw' 'lgname=$MEDIAWIKI_USERNAME'
    
    # 替换硬编码密码
    # 模式1: PASSWORD="123456qwE."
    safe_replace "$script" 'PASSWORD="123456qwE."' 'PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"'
    
    # 模式2: MEDIAWIKI_PASSWORD="123456qwE."
    safe_replace "$script" 'MEDIAWIKI_PASSWORD="123456qwE."' 'MEDIAWIKI_PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"'
    
    # 模式3: lgpassword=123456qwE. (不带引号的模式)
    safe_replace "$script" 'lgpassword=123456qwE.' 'lgpassword=$MEDIAWIKI_PASSWORD'
    
    # 添加API路径配置（如果不存在）
    if ! grep -q "API_PATH" "$script" && ! grep -q "MEDIAWIKI_API_PATH" "$script"; then
        if $DRY_RUN; then
            echo "  📝 需要添加API_PATH配置"
        else
            # 在URL配置后添加API_PATH
            sed -i '/MEDIAWIKI_URL\|URL=/a\API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"' "$script"
            echo "  ✅ 添加API_PATH配置"
        fi
    fi
    
    # 替换API调用中的硬编码路径
    # 模式: /api.php -> ${API_PATH}
    safe_replace "$script" '${URL}/api.php' '${URL}${API_PATH}'
    safe_replace "$script" '\${URL}/api.php' '\${URL}\${API_PATH}'
    
    # 模式: /api.php? -> ${API_PATH}?
    safe_replace "$script" '/api.php?' '${API_PATH}?'
    
    # 额外清理：echo语句中的硬编码域名
    safe_replace "$script" 'https://wiki.chsoc.com' 'https://wiki.example.com'
    safe_replace "$script" 'wiki.chsoc.com' 'wiki.example.com'
    
    # 检查是否仍有硬编码的wiki.chsoc.com
    if grep -F -q "wiki.chsoc.com" "$script"; then
        echo "  ⚠️  警告: 仍有硬编码的wiki.chsoc.com"
        if $DRY_RUN; then
            grep -n "wiki.chsoc.com" "$script"
        fi
    fi
    
    # 检查是否仍有硬编码的用户名/密码
    if grep -F -q "OpenClaw" "$script" || grep -F -q "123456qwE." "$script"; then
        echo "  ⚠️  警告: 仍有硬编码的凭据"
        if $DRY_RUN; then
            grep -n "OpenClaw\|123456qwE\." "$script" 2>/dev/null || true
        fi
    fi
    
    if ! $DRY_RUN; then
        new_lines=$(wc -l < "$script")
        echo "  📊 行数: $original_lines → $new_lines"
    fi
    
    echo ""
done

# 2. 清理README和其他文档文件
echo "--- 清理文档文件 ---"
for file in "${OTHER_FILES[@]}"; do
    if [ ! -f "$file" ]; then
        echo "❌ 文件不存在: $file"
        continue
    fi
    
    echo "📄 处理: $file"
    
    # 移除内部IP地址
    safe_replace "$file" "192.168.2.99" "your-wiki-host"
    
    # 移除特定域名
    safe_replace "$file" "chsoc.com" "wiki.example.com"
    
    # 移除硬编码的用户名/密码
    safe_replace "$file" "OpenClaw" "your_username"
    safe_replace "$file" "123456qwE\." "your_password"
    
    echo ""
done

# 3. 删除备份文件
echo "--- 删除备份文件 ---"
backup_files=$(find . -name "*.bak" -o -name "*.backup" -o -name "*~" 2>/dev/null || true)
if [ -n "$backup_files" ]; then
    echo "找到备份文件:"
    echo "$backup_files" | while read -r file; do
        echo "  $file"
        if ! $DRY_RUN; then
            rm -f "$file"
        fi
    done
else
    echo "无备份文件"
fi

# 4. 删除测试文件
echo ""
echo "--- 删除临时测试文件 ---"
test_files=(
    "test_openclaw_user.sh"
    "test_template_comparison.js"
    "config/mediawiki-config-example.sh.bak"
)

for file in "${test_files[@]}"; do
    if [ -f "$file" ]; then
        echo "🗑️  删除: $file"
        if ! $DRY_RUN; then
            rm -f "$file"
        fi
    fi
done

# 5. 更新package.json中的仓库信息（可选）
echo ""
echo "--- 更新package.json ---"
if [ -f "package.json" ]; then
    if $DRY_RUN; then
        echo "📝 需要更新repository字段"
        echo "  当前: $(grep -A2 -B2 '"repository"' package.json || echo '未设置')"
    else
        # 添加或更新repository字段
        if grep -q '"repository"' package.json; then
            echo "✅ repository字段已存在"
        else
            # 添加repository字段
            sed -i '/"license": "MIT",/a\  "repository": {\n    "type": "git",\n    "url": "https://github.com/your-username/mediawiki-tcm-editor.git"\n  },' package.json
            echo "✅ 添加repository字段"
        fi
    fi
fi

echo ""
if $DRY_RUN; then
    echo "✅ 干运行完成！"
    echo "要实际应用更改，请运行: $0"
else
    echo "✅ 清理完成！"
    echo ""
    echo "=== 下一步操作 ==="
    echo "1. 检查更改: git diff"
    echo "2. 提交更改: git add . && git commit -m '清理敏感信息'"
    echo "3. 推送到GitHub: git push origin main"
    echo ""
    echo "⚠️  注意："
    echo "   - 请确保 config/mediawiki-config-template.sh 存在"
    echo "   - 用户需要复制模板文件并填写自己的凭据"
    echo "   - 建议测试脚本功能是否正常"
fi