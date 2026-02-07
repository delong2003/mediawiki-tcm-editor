# 医案数据准备指南

## 目录结构建议

```
mediawiki-editor/
├── cases/                    # 医案数据目录
│   ├── 2026-02/             # 按年月组织
│   │   ├── 2026-02-06-气郁久痢.json
│   │   ├── 2026-02-07-脾胃虚寒.json
│   │   └── ...
│   ├── pending/             # 待处理医案
│   ├── processed/           # 已处理医案
│   └── templates/           # 数据模板
└── output/                  # 转换输出
    ├── wikitext/            # MediaWiki格式文件
    └── logs/                # 处理日志
```

## 数据准备流程

### 步骤1：复制模板
```bash
# 复制模板文件
cp templates/medical_case_template.json cases/pending/医案模板.json

# 或使用脚本创建新医案
./scripts/create_new_case.sh "医案标题"
```

### 步骤2：填写医案数据
编辑JSON文件，确保以下字段完整：

**必填字段**：
1. `title` - 页面标题（格式：`医案:YYYY-MM-DD-简要描述`）
2. `patient` - 患者信息（性别，年龄）
3. `chief_complaint` - 主诉
4. `symptoms` - 症状数组（至少1项）
5. `prescription` - 处方名称
6. `effect` - 疗效
7. `doctor` - 医家姓名

**推荐填写字段**：
8. `clinical_manifestation` - 临床表现
9. `pathogenesis_analysis` - 病机分析
10. `treatment_principle` - 治则治法
11. `prescription_detail` - 处方详情

### 步骤3：数据验证
```bash
# 验证JSON格式
python3 -m json.tool cases/pending/医案.json > /dev/null && echo "✓ JSON格式正确"

# 验证必填字段
node scripts/validate_case.js cases/pending/医案.json
```

### 步骤4：测试转换
```bash
# 转换为MediaWiki格式
node scripts/converter.js medical_case cases/pending/医案.json

# 保存转换结果
node scripts/converter.js medical_case cases/pending/医案.json > output/wikitext/医案.wiki
```

### 步骤5：质量检查
检查生成的内容：
1. 信息框字段是否完整
2. 分类是否正确
3. 格式是否符合MediaWiki要求
4. 是否有乱码或格式错误

## 批量处理脚本

### 1. 创建新医案脚本
```bash
#!/bin/bash
# create_new_case.sh

if [ -z "$1" ]; then
    echo "用法: $0 \"医案标题\""
    exit 1
fi

# 生成文件名（移除特殊字符）
filename=$(echo "$1" | tr -cd '[:alnum:]-_' | tr ' ' '-')
filepath="cases/pending/$(date +%Y-%m-%d)-${filename}.json"

# 复制模板
cp templates/medical_case_template.json "$filepath"

# 更新标题
sed -i "s/医案:YYYY-MM-DD-简要描述/医案:$(date +%Y-%m-%d)-$1/" "$filepath"
sed -i "s/YYYY-MM-DD/$(date +%Y-%m-%d)/" "$filepath"

echo "已创建医案文件: $filepath"
echo "请编辑此文件填写医案内容"
```

### 2. 批量验证脚本
```bash
#!/bin/bash
# validate_batch.sh

echo "=== 批量验证医案数据 ==="
echo ""

for case_file in cases/pending/*.json; do
    echo "验证: $(basename "$case_file")"
    
    # 检查JSON格式
    if python3 -m json.tool "$case_file" > /dev/null 2>&1; then
        echo "  ✓ JSON格式正确"
    else
        echo "  ✗ JSON格式错误"
        continue
    fi
    
    # 检查必填字段
    if jq -e '.patient and .chief_complaint and .symptoms and .prescription and .effect' "$case_file" > /dev/null 2>&1; then
        echo "  ✓ 必填字段完整"
    else
        echo "  ✗ 缺少必填字段"
    fi
    
    echo ""
done
```

### 3. 批量转换脚本
```bash
#!/bin/bash
# convert_batch.sh

echo "=== 批量转换医案数据 ==="
echo ""

# 创建输出目录
mkdir -p output/wikitext/$(date +%Y-%m)

for case_file in cases/pending/*.json; do
    base_name=$(basename "$case_file" .json)
    output_file="output/wikitext/$(date +%Y-%m)/${base_name}.wiki"
    
    echo "转换: $base_name"
    
    # 转换为MediaWiki格式
    if node scripts/converter.js medical_case "$case_file" > "$output_file" 2>&1; then
        echo "  ✓ 转换成功: $output_file"
        
        # 移动到已处理目录
        mv "$case_file" "cases/processed/${base_name}.json"
    else
        echo "  ✗ 转换失败"
    fi
    
    echo ""
done

echo "批量转换完成！"
echo "输出目录: output/wikitext/$(date +%Y-%m)"
```

## 数据质量控制

### 1. 命名规范
- 文件名：`YYYY-MM-DD-简要描述.json`
- 页面标题：`医案:YYYY-MM-DD-简要描述`
- 避免特殊字符：`/ \ : * ? " < > |`

### 2. 分类规范
使用预定义分类（参考 `config/categories.json`）：
```json
{
  "categories": [
    "中医医案",
    "脾胃病证",        # 根据病证选择
    "彭子益圆运动理论", # 根据理论选择
    "戴益生医案"       # 根据医家选择
  ]
}
```

### 3. 内容规范
- **临床表现**：包含舌象、脉象等诊断信息
- **病机分析**：分点说明，逻辑清晰
- **处方详情**：药物、用量、用法完整
- **按语**：体现理论思考和临床心得

### 4. 参考文献格式
```json
{
  "references": [
    "《书名》，作者著",
    "期刊文章标题，作者，期刊名，年份",
    "网站文章标题，网址"
  ]
}
```

## 常见问题处理

### 1. JSON格式错误
```bash
# 修复JSON格式
jq . cases/pending/医案.json > cases/pending/医案_fixed.json
mv cases/pending/医案_fixed.json cases/pending/医案.json
```

### 2. 编码问题
```bash
# 转换编码为UTF-8
iconv -f GBK -t UTF-8 cases/pending/医案.json > cases/pending/医案_utf8.json
mv cases/pending/医案_utf8.json cases/pending/医案.json
```

### 3. 特殊字符处理
```bash
# 转义特殊字符
sed -i 's/"/\\"/g' cases/pending/医案.json
```

### 4. 数据备份
```bash
# 每日备份
backup_dir="backup/$(date +%Y-%m-%d)"
mkdir -p "$backup_dir"
cp -r cases/ "$backup_dir/"
cp -r output/ "$backup_dir/"
```

## 高级功能

### 1. 从飞书文档导入
```bash
# 需要飞书API集成
# 将飞书文档转换为医案JSON格式
node scripts/feishu_to_case.js 飞书文档token
```

### 2. 数据统计
```bash
# 统计医案数量
count=$(find cases/ -name "*.json" | wc -l)
echo "总医案数: $count"

# 按医家统计
jq -r '.doctor' cases/**/*.json | sort | uniq -c
```

### 3. 质量报告
```bash
#!/bin/bash
# quality_report.sh

echo "=== 医案数据质量报告 ==="
echo "生成时间: $(date)"
echo ""

# 统计各类别
echo "1. 数据完整性统计:"
complete=0
total=0

for case_file in cases/**/*.json; do
    ((total++))
    if jq -e '.clinical_manifestation and .pathogenesis_analysis and .prescription_detail' "$case_file" > /dev/null 2>&1; then
        ((complete++))
    fi
done

echo "   完整医案: $complete/$total ($((complete*100/total))%)"
echo ""

# 分类统计
echo "2. 分类使用统计:"
jq -r '.categories[]?' cases/**/*.json 2>/dev/null | sort | uniq -c | sort -rn
```

## 准备就绪检查清单

- [ ] 创建了医案数据目录结构
- [ ] 复制了医案数据模板
- [ ] 填写了至少3个测试医案
- [ ] 验证了JSON格式
- [ ] 测试了内容转换
- [ ] 检查了生成的内容质量
- [ ] 建立了数据备份机制
- [ ] 设置了分类规范

## 下一步：网络部署

完成数据准备后，下一步是将技能部署到能访问wiki.wiki.example.com的内部网络机器：

1. **复制技能文件**到内网机器
2. **配置环境变量**（URL、用户名、密码）
3. **测试连接**和用户权限
4. **批量上传**医案数据

详细部署指南请参考：[INTERNAL_NETWORK_GUIDE.md](INTERNAL_NETWORK_GUIDE.md)

---
**最后更新**: 2026-02-06  
**版本**: 1.0  
**维护者**: MediaWiki Editor技能团队