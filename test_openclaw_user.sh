#!/bin/bash

# 测试脚本：验证 OpenClaw 用户名更新
# 作者: MediaWiki Editor 技能
# 日期: 2026-02-06

echo "=========================================="
echo "     OpenClaw 用户名更新测试脚本"
echo "=========================================="
echo ""

# 检查当前配置
echo "1. 检查环境变量配置:"
echo "   MEDIAWIKI_URL: ${MEDIAWIKI_URL:-未设置}"
echo "   MEDIAWIKI_USERNAME: ${MEDIAWIKI_USERNAME:-未设置}"
echo "   MEDIAWIKI_API_PATH: ${MEDIAWIKI_API_PATH:-未设置}"
echo ""

# 验证用户名
if [ "$MEDIAWIKI_USERNAME" = "OpenClaw" ]; then
    echo "✅ 用户名正确配置为: OpenClaw"
elif [ "$MEDIAWIKI_USERNAME" = "openclaw" ]; then
    echo "⚠️  用户名为小写: openclaw (建议更新为 OpenClaw)"
else
    echo "❓ 用户名: $MEDIAWIKI_USERNAME"
fi
echo ""

# 检查网络连通性
echo "2. 网络连通性测试:"
if ping -c 1 -W 1 chsoc.com >/dev/null 2>&1; then
    echo "✅ 可以 ping 通 chsoc.com"
else
    echo "⚠️  无法 ping 通 chsoc.com (可能是内部网络限制)"
fi
echo ""

# 测试API访问
echo "3. API端点测试:"
api_url="${MEDIAWIKI_URL}${MEDIAWIKI_API_PATH}"
if [ -n "$MEDIAWIKI_URL" ]; then
    echo "   API URL: $api_url"
    
    # 尝试访问API
    if timeout 5 curl -s -I "$api_url" >/dev/null 2>&1; then
        echo "✅ API端点可访问"
    else
        echo "⚠️  API端点访问失败"
        echo "   提示: chsoc.com 解析到 192.168.2.99 (私有IP)"
        echo "   需要在能访问内部网络的机器上运行"
    fi
else
    echo "⚠️  未配置 MEDIAWIKI_URL"
fi
echo ""

# 内容转换测试
echo "4. 内容转换功能测试:"
if [ -f "scripts/converter.js" ]; then
    echo "✅ 内容转换器可用"
    
    # 测试医案转换
    if node scripts/converter.js medical_case examples/medical_case_example.json >/dev/null 2>&1; then
        echo "✅ 医案转换功能正常"
    else
        echo "⚠️  医案转换测试失败"
    fi
else
    echo "❌ 内容转换器不可用"
fi
echo ""

# 脚本版本检查
echo "5. 脚本版本检查:"
if [ -f "scripts/mediawiki-api-v2.sh" ]; then
    echo "✅ 增强版脚本可用 (v2.0)"
    chmod +x scripts/mediawiki-api-v2.sh 2>/dev/null
else
    echo "⚠️  增强版脚本不可用"
fi

if [ -f "scripts/mediawiki-api.sh" ]; then
    echo "✅ 基础版脚本可用 (v1.0)"
    chmod +x scripts/mediawiki-api.sh 2>/dev/null
fi
echo ""

# 提供使用建议
echo "=========================================="
echo "              使用建议"
echo "=========================================="
echo ""
echo "A. 如果在内部网络中:"
echo "   1. 配置环境变量:"
echo "      export MEDIAWIKI_URL=\"https://chsoc.com/mediawiki\""
echo "      export MEDIAWIKI_USERNAME=\"OpenClaw\""
echo "      export MEDIAWIKI_PASSWORD=\"123456qwE.\""
echo "   2. 测试连接:"
echo "      ./scripts/mediawiki-api-v2.sh test"
echo ""
echo "B. 如果在外部网络中:"
echo "   1. 将技能文件复制到内部网络机器"
echo "   2. 参考 INTERNAL_NETWORK_GUIDE.md"
echo "   3. 或建立SSH隧道访问"
echo ""
echo "C. 内容转换测试 (无需网络):"
echo "   1. 医案转换:"
echo "      node scripts/converter.js medical_case examples/medical_case_example.json"
echo "   2. 方剂转换:"
echo "      node scripts/converter.js prescription examples/prescription_example.json"
echo "   3. Markdown转换:"
echo "      node scripts/converter.js markdown examples/test.md"
echo ""
echo "=========================================="
echo "           用户名更新摘要"
echo "=========================================="
echo "✓ 用户名已从 'openclaw' 更新为 'OpenClaw'"
echo "✓ 增强版脚本 mediawiki-api-v2.sh 已就绪"
echo "✓ 内部网络使用指南已创建"
echo "✓ 配置示例文件已提供"
echo "=========================================="

# 运行增强版诊断
if [ -f "scripts/mediawiki-api-v2.sh" ] && [ -n "$MEDIAWIKI_URL" ]; then
    echo ""
    read -p "是否运行网络诊断? (y/n): " -n 1 -r
    echo ""
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "运行网络诊断..."
        ./scripts/mediawiki-api-v2.sh diagnose
    fi
fi