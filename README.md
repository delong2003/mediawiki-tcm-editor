# MediaWiki Editor 技能

MediaWiki页面编辑器技能，专为中医医案内容优化，支持页面创建、编辑、管理、批量导入等功能。

**用户名已更新为：your_username**

## 🚨 重要通知

您的MediaWiki站点位于内部网络：
- 域名: `wiki.example.com` → 解析到 `your-wiki-host` (私有IP)
- **需要在能访问此内部网络的机器上运行脚本**

详细指南请查看: [INTERNAL_NETWORK_GUIDE.md](INTERNAL_NETWORK_GUIDE.md)

## 功能特性

### 核心功能
- **页面操作**：创建、编辑、删除、移动页面
- **内容转换**：Markdown、JSON数据转MediaWiki格式
- **模板系统**：预定义中医医案、方剂、理论模板
- **批量处理**：批量导入医案数据到wiki
- **同步功能**：与飞书文档同步
- **网络诊断**：增强的网络连通性检测

### 中医专用功能
- **医案模板**：标准化中医医案页面
- **方剂模板**：中药方剂信息页面
- **理论模板**：中医理论解析页面
- **分类管理**：中医专业分类系统

## 安装与配置

### 1. 安装技能
```bash
cd /root/.openclaw/workspace
npx skills add ./mediawiki-editor
```

### 2. 配置MediaWiki访问信息

**用户名已更新为：your_username**

#### 方法一：环境变量（推荐）
```bash
export MEDIAWIKI_URL="https://wiki.example.com/mediawiki"
export MEDIAWIKI_USERNAME="your_username"           # 用户名已更新
export MEDIAWIKI_PASSWORD="your_password"         # 您的密码
export MEDIAWIKI_API_PATH="/w/api.php"
export MEDIAWIKI_TIMEOUT="30"
```

#### 方法二：配置文件
创建 `~/.mediawiki-config` 文件：
```bash
MEDIAWIKI_URL="https://wiki.example.com/mediawiki"
MEDIAWIKI_USERNAME="your_username"           # 用户名已更新
MEDIAWIKI_PASSWORD="your_password"         # 您的密码
MEDIAWIKI_API_PATH="/w/api.php"
MEDIAWIKI_TIMEOUT="30"
```

#### 方法三：使用内置配置示例
```bash
# 复制配置示例
cp config/mediawiki-config-example.sh ~/.mediawiki-config

# 编辑配置
nano ~/.mediawiki-config

# 加载配置
source ~/.mediawiki-config
```

### 3. 安装依赖
```bash
cd /root/.openclaw/workspace/mediawiki-editor
npm install
```

## 使用说明

### 基本使用

#### 1. 网络诊断（首先执行）
```bash
# 使用增强版脚本 v2.0
./scripts/mediawiki-api-v2.sh diagnose

# 完整连接测试
./scripts/mediawiki-api-v2.sh test
```

#### 2. 创建医案页面
```bash
# 准备医案数据
node scripts/converter.js medical_case examples/medical_case_example.json > case.wiki

# 上传到MediaWiki（使用v2脚本）
./scripts/mediawiki-api-v2.sh edit_page "医案:2026-02-06-气郁久痢" "$(cat case.wiki)" "新增中医医案"
```

#### 3. 批量导入
创建批量导入脚本 `import_cases.sh`：
```bash
#!/bin/bash
# 批量导入医案（使用v2脚本）

# 加载配置
source ~/.mediawiki-config

for case_file in cases/*.json; do
    title=$(jq -r '.title' "$case_file")
    content=$(node scripts/converter.js medical_case "$case_file")
    
    # 使用v2脚本上传
    result=$(./scripts/mediawiki-api-v2.sh edit_page "$title" "$content" "批量导入医案")
    
    if [ "$result" = "success" ]; then
        echo "✓ 成功导入: $title"
    else
        echo "✗ 导入失败: $title"
    fi
    
    sleep 1
done
```

### 高级功能

#### 1. 从飞书文档同步
```bash
# 需要配合飞书API
# 先获取飞书文档内容，转换为MediaWiki格式，再上传
```

#### 2. 定时同步
使用cron定时任务：
```bash
# 每天凌晨1点同步
0 1 * * * cd /path/to/mediawiki-editor && ./scripts/sync_feishu.sh
```

#### 3. 内容审核流程
```bash
# 1. 生成草稿页面
# 2. 发送审核通知
# 3. 审核通过后发布正式页面
```

## 模板系统

### 可用模板
1. **medical_case** - 中医医案模板
2. **prescription** - 方剂信息模板
3. **theory** - 理论解析模板

### 自定义模板
1. 在 `config/templates/` 目录创建新模板
2. 使用Mustache语法
3. 在converter.js中添加对应的转换函数

## 示例

### 医案示例
```bash
# 查看示例医案转换结果
node scripts/converter.js medical_case examples/medical_case_example.json
```

### 方剂示例
```bash
# 查看示例方剂转换结果
node scripts/converter.js prescription examples/prescription_example.json
```

### 理论示例
```bash
# 查看示例理论转换结果
node scripts/converter.js theory examples/theory_example.json
```

## 故障排除

### 常见问题

#### 1. 网络连接失败
- **问题**: 域名解析到私有IP (your-wiki-host)
- **解决**: 在能访问内部网络的机器上运行脚本
- **验证**: 使用 `./scripts/mediawiki-api-v2.sh diagnose`

#### 2. 登录失败
- **问题**: 用户名或密码错误
- **检查**: 用户名应为 `your_username` (注意大小写)
- **验证**: 密码是否正确，用户是否有编辑权限
- **测试**: 手动登录网站验证凭证

#### 3. API路径错误
- **问题**: 404 Not Found
- **检查**: `MEDIAWIKI_API_PATH` 设置是否正确
- **测试**: 访问 `https://wiki.example.com/mediawiki/w/api.php`

#### 4. 编辑失败
- **检查**: 页面权限设置
- **验证**: 编辑token获取
- **查看**: 详细错误信息

#### 5. 内容格式错误
- **检查**: 必填字段是否完整
- **验证**: 模板语法是否正确
- **查看**: 转换日志输出

### 调试模式
```bash
# 开启详细日志 (v2脚本)
DEBUG=1 ./scripts/mediawiki-api-v2.sh test 2>&1 | tee debug.log

# 网络诊断
./scripts/mediawiki-api-v2.sh diagnose
```

## 开发指南

### 项目结构
```
mediawiki-editor/
├── SKILL.md                      # 技能核心说明
├── README.md                     # 本文档
├── INTERNAL_NETWORK_GUIDE.md     # 内部网络使用指南
├── package.json                  # 依赖配置
├── config/                      # 配置文件
│   ├── templates/               # 模板文件 (3个)
│   ├── categories.json          # 中医分类系统
│   └── mediawiki-config-example.sh # 配置示例
├── scripts/                     # 脚本文件
│   ├── mediawiki-api.sh         # API封装 (v1)
│   ├── mediawiki-api-v2.sh      # API封装 (v2增强版)
│   └── converter.js             # 内容转换器
├── examples/                    # 使用示例
│   ├── test.md                  # Markdown示例
│   ├── medical_case_example.json # 医案示例
│   ├── prescription_example.json # 方剂示例
│   └── theory_example.json      # 理论示例
└── .gitignore                   # Git忽略文件
```

### 扩展功能
1. **添加新模板**：在 `config/templates/` 创建模板
2. **添加转换函数**：在 `converter.js` 中添加新函数
3. **集成新API**：在 `scripts/` 目录添加新脚本

## 更新日志

### v2.0 (2026-02-06)
- **用户名更新**: `openclaw` → `your_username`
- **增强脚本**: 新增 `mediawiki-api-v2.sh` 增强版
- **网络诊断**: 添加详细的网络连通性检测
- **内部网络指南**: 创建 `INTERNAL_NETWORK_GUIDE.md`
- **配置示例**: 新增 `config/mediawiki-config-example.sh`
- **错误处理**: 改进的错误处理和用户反馈

### v1.0 (2026-02-06)
- 初始版本发布
- 基础API功能 (`mediawiki-api.sh`)
- 内容转换器 (`converter.js`)
- 模板系统 (3个预定义模板)
- 示例数据和使用文档

## 贡献指南

### 提交问题
1. 描述问题现象
2. 提供复现步骤
3. 附上相关日志

### 提交代码
1. Fork项目
2. 创建功能分支
3. 提交Pull Request

## 许可证

MIT License

## 联系方式

- 问题反馈：提交GitHub Issue
- 功能建议：提交Feature Request
- 合作联系：通过your_username社区