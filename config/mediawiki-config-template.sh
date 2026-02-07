#!/bin/bash

# MediaWiki 配置模板
# 请复制此文件为 mediawiki-config.sh 并填写您的凭据
# 使用: source config/mediawiki-config.sh

# MediaWiki 站点配置
export MEDIAWIKI_URL="https://wiki.example.com"  # 您的wiki站点URL
export MEDIAWIKI_USERNAME="your_username"        # 您的用户名
export MEDIAWIKI_PASSWORD="your_password"        # 您的密码

# API 路径（默认是 /w/api.php，有些wiki使用 /api.php）
export MEDIAWIKI_API_PATH="/w/api.php"

# 超时设置（秒）
export MEDIAWIKI_TIMEOUT="30"

# 可选：代理设置（如果需要）
# export MEDIAWIKI_PROXY="http://proxy.example.com:8080"

# 验证配置
echo "=== MediaWiki 配置 ==="
echo "站点URL: $MEDIAWIKI_URL"
echo "用户名: $MEDIAWIKI_USERNAME"
echo "API路径: $MEDIAWIKI_API_PATH"
echo "超时设置: ${MEDIAWIKI_TIMEOUT}秒"
echo ""

# 使用方法
echo "=== 使用方法 ==="
echo "1. 编辑此文件，填写您的凭据"
echo "2. 重命名为 mediawiki-config.sh"
echo "3. 加载配置: source config/mediawiki-config.sh"
echo "4. 测试连接: ./scripts/mediawiki-api.sh test"
echo ""

# 注意：将此文件添加到 .gitignore，不要提交包含真实凭据的文件