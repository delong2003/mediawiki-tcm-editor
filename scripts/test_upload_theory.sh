#!/bin/bash

# 测试理论上传脚本

set -e

# 配置
URL="${MEDIAWIKI_URL:-https://wiki.example.com}"
API_PATH="${MEDIAWIKI_API_PATH:-/w/api.php}"
USERNAME="${MEDIAWIKI_USERNAME:-your_username}"
PASSWORD="${MEDIAWIKI_PASSWORD:-your_password}"
COOKIE_FILE="/tmp/test-theory-cookie-$$.txt"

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

echo "=== 测试理论上传 ==="
echo "站点: $URL"
echo "用户名: $USERNAME"
echo ""

# 1. 创建测试理论数据
echo "1. 创建测试理论数据..."
TEST_THEORY='{
  "title": "理论:彭子益圆运动理论",
  "name": "彭子益圆运动理论",
  "proposer": "彭子益",
  "source": "《圆运动的古中医学》",
  "core_concepts": "人体生命活动是一个圆运动系统，中气如轴，四维如轮，左升右降，升降相因。",
  "application_domains": "中医理论、临床辨证、方剂运用、养生保健",
  "basic_concepts": "1. **圆运动**：人体气血阴阳的循环运动，如同一个圆形轨道。\\n2. **中气如轴**：脾胃中气为圆运动的轴心，轴转则轮行。\\n3. **四维如轮**：肝心肺肾为圆运动的四个轮周，围绕中轴旋转。\\n4. **左升右降**：肝木左升，肺金右降，形成圆运动的动力。\\n5. **升降相因**：升降出入是生命活动的基本形式。",
  "theoretical_system": "彭子益圆运动理论体系：\\n1. **生理观**：人体正常生理状态是圆运动通畅、升降有序。\\n2. **病理观**：疾病的发生是圆运动失调，或轴停，或轮滞。\\n3. **诊断观**：通过脉象、舌象等判断圆运动状态。\\n4. **治疗观**：恢复圆运动，调畅升降气机。\\n5. **方药观**：方剂药物在圆运动中的作用定位。",
  "clinical_applications": "1. **脾胃病证**：恢复中轴旋转，治疗脾胃虚寒、升降失常。\\n2. **肝胆病证**：调畅左升之路，治疗肝气郁结、肝阳上亢。\\n3. **肺系病证**：疏通右降之机，治疗肺气不降、咳嗽喘促。\\n4. **心肾不交**：调节心肾水火，治疗失眠、心悸、腰膝酸软。\\n5. **整体调节**：多系统疾病从圆运动角度整体治疗。",
  "modern_development": "1. **理论完善**：现代医家结合系统论、控制论深化圆运动理论。\\n2. **临床验证**：大量临床案例证实圆运动理论的有效性。\\n3. **实验研究**：从生物节律、神经内分泌角度研究圆运动。\\n4. **国际交流**：圆运动理论逐渐被国际中医界接受和应用。",
  "related_theories": "1. **《黄帝内经》气机升降理论**\\n2. **黄元御《四圣心源》一气周流理论**\\n3. **郑钦安火神派阳主阴从理论**\\n4. **现代时间医学、生物节律理论**",
  "references": [
    "《圆运动的古中医学》，彭子益著",
    "《彭子益医书合集》，李可整理",
    "《中医圆运动理论与实践》，现代研究论文集"
  ],
  "categories": [
    "中医理论",
    "彭子益圆运动理论",
    "经典理论",
    "现代发展",
    "中医基础理论"
  ]
}'

# 保存为临时文件
TEMP_FILE="/tmp/test_theory.json"
echo "$TEST_THEORY" > "$TEMP_FILE"

# 2. 转换为MediaWiki格式
echo "2. 转换为MediaWiki格式..."
WIKITEXT=$(node scripts/converter.js theory "$TEMP_FILE" 2>/dev/null)

if [ -z "$WIKITEXT" ]; then
    echo "错误: 转换失败"
    exit 1
fi

echo "  内容长度: ${#WIKITEXT} 字符"

# 验证格式
if echo "$WIKITEXT" | grep -q "{{理论信息"; then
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

# 5. 上传理论页面
echo ""
echo "5. 上传理论页面..."
TITLE="理论:彭子益圆运动理论"
echo "  标题: $TITLE"
echo "  摘要: 测试理论上传功能"

EDIT_RESPONSE=$(curl -s -X POST -b "$COOKIE_FILE" "${URL}${API_PATH}" \
    --data-urlencode "action=edit" \
    --data-urlencode "title=$TITLE" \
    --data-urlencode "text=$WIKITEXT" \
    --data-urlencode "summary=测试理论上传功能" \
    --data-urlencode "token=$CSRF_TOKEN" \
    --data-urlencode "format=json")

EDIT_RESULT=$(echo "$EDIT_RESPONSE" | jq -r '.edit.result // empty')

if [ "$EDIT_RESULT" = "Success" ]; then
    PAGEID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.pageid // empty')
    REVID=$(echo "$EDIT_RESPONSE" | jq -r '.edit.newrevid // empty')
    echo "  ✅ 理论上传成功！"
    echo "    页面ID: $PAGEID"
    echo "    修订ID: $REVID"
    echo ""
    echo "理论链接: ${URL}/index.php?title=理论:彭子益圆运动理论"
else
    echo "  ❌ 理论上传失败"
    REASON=$(echo "$EDIT_RESPONSE" | jq -r '.edit.reason // .error.info // "未知错误"')
    echo "    原因: $REASON"
    exit 1
fi

# 清理临时文件
rm -f "$TEMP_FILE"

echo ""
echo "✅ 理论上传测试完成！"