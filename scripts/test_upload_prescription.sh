#!/bin/bash

# 测试方剂上传脚本

set -e

# 配置
URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/test-prescription-cookie-$$.txt"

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

echo "=== 测试方剂上传 ==="
echo "站点: $URL"
echo "用户名: $USERNAME"
echo ""

# 1. 创建测试方剂数据
echo "1. 创建测试方剂数据..."
TEST_PRESCRIPTION='{
  "title": "方剂:理中丸",
  "name": "理中丸",
  "source": "《伤寒论》",
  "composition": "人参、干姜、白术、炙甘草",
  "efficacy": "温中祛寒，补气健脾",
  "indications": "脾胃虚寒证。症见脘腹冷痛，呕吐泄泻，食欲不振，四肢不温，舌淡苔白，脉沉细或沉迟无力。",
  "usage": "上四味，捣筛，蜜和为丸，如鸡子黄许大。以沸汤数合，和一丸，研碎，温服之，日三四、夜二服。现代用法：丸剂每次8-10丸，每日2-3次，温水送服；或作汤剂水煎，每日1剂，分2-3次温服。",
  "contraindications": "实热证、阴虚火旺证、湿热证忌用。",
  "modern_research": "现代药理研究表明，理中丸具有抗溃疡、调节胃肠运动、增强免疫功能等作用。",
  "formula_analysis": "方中干姜为君药，温中散寒，恢复脾阳。人参为臣药，补气健脾，助干姜温运中阳。白术为佐药，燥湿健脾，助人参补脾益气。炙甘草为使药，益气和中，调和诸药。四药合用，温中补虚，健脾益气，使中焦之寒得辛热而去，中焦之虚得甘温而复，清阳升而浊阴降，运化健而中焦治。",
  "clinical_application": "1. 慢性胃炎、消化性溃疡属脾胃虚寒者。\\n2. 功能性消化不良、肠易激综合征（腹泻型）。\\n3. 慢性肠炎、慢性腹泻。\\n4. 术后脾胃功能恢复。\\n5. 慢性疲劳综合征属脾肾阳虚者。",
  "modifications": "1. 寒重者，加附子，名附子理中丸。\\n2. 湿重者，加茯苓、泽泻。\\n3. 气滞者，加木香、砂仁。\\n4. 血虚者，加当归、白芍。",
  "modern_studies": "现代研究表明，理中丸能显著提高胃黏膜血流量，增强胃黏膜屏障功能，调节胃肠激素水平，改善胃肠运动功能。",
  "references": [
    "《伤寒论》，张仲景著",
    "《方剂学》，全国中医药行业高等教育规划教材",
    "《中药药理与临床应用》，陈奇主编"
  ],
  "categories": [
    "方剂",
    "经方",
    "脾胃方",
    "温里剂",
    "《伤寒论》方"
  ]
}'

# 保存为临时文件
TEMP_FILE="/tmp/test_prescription.json"
echo "$TEST_PRESCRIPTION" > "$TEMP_FILE"

# 2. 转换为MediaWiki格式
echo "2. 转换为MediaWiki格式..."
WIKITEXT=$(node scripts/converter.js prescription "$TEMP_FILE" 2>/dev/null)

if [ -z "$WIKITEXT" ]; then
    echo "错误: 转换失败"
    exit 1
fi

echo "  内容长度: ${#WIKITEXT} 字符"

# 验证格式
if echo "$WIKITEXT" | grep -q "{{方剂信息"; then
    echo "  ✅ 包含信息框开始标记"
else
    echo "  ❌ 缺少信息框开始标记"
    exit 1
fi

# 3. 登录
echo ""
echo "3. 登录..."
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

# 4. 获取CSRF token
echo ""
echo "4. 获取CSRF token..."
CSRF_RESPONSE=$(curl -s -b "$COOKIE_FILE" "${URL}${API_PATH}?action=query&meta=tokens&type=csrf&format=json")
CSRF_TOKEN=$(echo "$CSRF_RESPONSE" | jq -r '.query.tokens.csrftoken // empty')

if [ -z "$CSRF_TOKEN" ]; then
    echo "错误: 无法获取CSRF token"
    exit 1
fi

echo "  ✅ CSRF token获取成功"

# 5. 上传方剂页面
echo ""
echo "5. 上传方剂页面..."
TITLE="方剂:理中丸"
echo "  标题: $TITLE"
echo "  摘要: 测试方剂上传功能"

EDIT_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=edit" \
    --data-urlencode "title=$TITLE" \
    --data-urlencode "text=$WIKITEXT" \
    --data-urlencode "summary=测试方剂上传功能" \
    --data-urlencode "token=$CSRF_TOKEN" \
    --data-urlencode "format=json")

EDIT_RESULT=$(echo "$EDIT_RESPONSE" | jq -r '.edit.result // empty')

if [ "$EDIT_RESULT" = "Success" ]; then
    PAGEID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.pageid // empty')
    REVID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.newrevid // empty')
    echo "  ✅ 方剂上传成功！"
    echo "    页面ID: $PAGEID"
    echo "    修订ID: $REVID"
    echo ""
    echo "方剂链接: ${URL}/index.php?title=方剂:理中丸"
else
    echo "  ❌ 方剂上传失败"
    REASON=$(echo "$EDIT_RESPONSE" | jq -r '.edit.reason // .error.info // "未知错误"')
    echo "    原因: $REASON"
    exit 1
fi

# 清理临时文件
rm -f "$TEMP_FILE"

echo ""
echo "✅ 方剂上传测试完成！"