---
name: mediawiki-editor
description: MediaWiki页面编辑器技能，支持创建、编辑、管理MediaWiki页面，专为中医医案内容优化
---

# MediaWiki Editor 技能

MediaWiki页面编辑器技能，提供完整的MediaWiki页面管理功能，特别针对中医医案内容优化。

## 激活时机

当需要执行以下操作时激活此技能：

1. **创建新的MediaWiki页面** - 将中医医案、方剂信息等内容发布到wiki
2. **编辑现有页面** - 更新内容、添加信息
3. **批量处理** - 导入多个医案到wiki
4. **格式转换** - 将飞书文档、Markdown转换为MediaWiki格式
5. **页面管理** - 查询、删除、移动页面
6. **分类管理** - 添加/移除页面分类
7. **模板应用** - 使用预定义模板创建标准化页面

## 核心功能

### 1. 页面操作
- **create_page(title, content, summary)** - 创建新页面
- **edit_page(title, content, summary)** - 编辑现有页面
- **get_page(title)** - 获取页面内容
- **delete_page(title, reason)** - 删除页面
- **move_page(old_title, new_title, reason)** - 移动/重命名页面

### 2. 内容转换
- **markdown_to_wikitext(markdown)** - Markdown转MediaWiki格式
- **feishu_to_wikitext(feishu_doc_token)** - 飞书文档转MediaWiki格式
- **apply_template(template_name, data)** - 应用预定义模板

### 3. 医案专用功能
- **create_medical_case(case_data)** - 创建中医医案页面
- **batch_import_cases(cases_list)** - 批量导入医案
- **sync_feishu_docs(folder_token)** - 同步飞书文件夹到wiki

### 4. 查询与搜索
- **search_pages(query)** - 搜索页面
- **get_page_categories(title)** - 获取页面分类
- **list_pages_in_category(category)** - 列出分类下的页面

## 使用前准备

### 1. 配置MediaWiki访问信息
技能需要以下配置信息：
```json
{
  "mediawiki": {
    "url": "https://wiki.example.com",
    "username": "your_username",
    "password": "your_password",
    "api_path": "/w/api.php"
  }
}
```

### 2. 设置环境变量（推荐）
```bash
export MEDIAWIKI_URL="https://wiki.example.com"
export MEDIAWIKI_USERNAME="your_username"
export MEDIAWIKI_PASSWORD="your_password"
```

## 使用说明

### 基本使用流程

#### 1. 创建中医医案页面
```
使用技能：mediawiki-editor
操作：create_medical_case
参数：
  - title: "医案:2026-02-06-气郁久痢"
  - patient: "女，39岁"
  - chief_complaint: "气郁久痢，元阳下陷"
  - symptoms: ["泄泻不觉", "胸满", "食纳很差", "身体瘦消"]
  - prescription: "补中益气汤合真人养脏汤加减"
  - effect: "1剂泻止"
  - doctor: "戴益生"
  - theory_analysis: "圆运动理论解析内容..."
```

#### 2. 从飞书文档创建页面
```
使用技能：mediawiki-editor  
操作：feishu_to_wikitext
参数：
  - doc_token: "飞书文档token"
  - wiki_title: "目标页面标题"
  - categories: ["中医医案", "脾胃虚寒证"]
```

#### 3. 批量导入医案
```
使用技能：mediawiki-editor
操作：batch_import_cases
参数：
  - cases_file: "cases.json"
  - template: "medical_case"
  - dry_run: false
```

### 高级功能

#### 1. 自动化同步
- 定时检查飞书文件夹更新
- 自动创建/更新对应的wiki页面
- 发送通知确认

#### 2. 模板系统
预定义模板包括：
- **medical_case** - 中医医案模板
- **prescription** - 方剂信息模板  
- **theory** - 理论解析模板
- **book_reference** - 文献参考模板

#### 3. 质量控制
- 内容格式校验
- 必填字段检查
- 重复页面检测
- 编辑冲突处理

## 配置文件

技能目录结构：
```
mediawiki-editor/
├── SKILL.md              # 技能说明（本文件）
├── config/
│   ├── templates/        # 模板文件
│   │   ├── medical_case.mustache
│   │   ├── prescription.mustache
│   │   └── theory.mustache
│   └── categories.json   # 分类定义
├── scripts/
│   ├── mediawiki-api.js  # API封装
│   ├── converter.js      # 格式转换
│   └── sync.js           # 同步脚本
└── examples/             # 使用示例
```

## 错误处理

### 常见错误及解决方案

1. **认证失败**
   - 检查用户名密码
   - 确认API权限
   - 验证bot权限

2. **编辑冲突**
   - 获取最新版本
   - 合并更改
   - 使用乐观锁机制

3. **网络问题**
   - 重试机制
   - 超时设置
   - 本地缓存

4. **内容格式错误**
   - 格式校验
   - 自动修正
   - 人工审核

## 最佳实践

### 1. 页面命名规范
- 医案：`医案:YYYY-MM-DD-简要描述`
- 方剂：`方剂:方剂名称`
- 理论：`理论:理论名称`
- 医家：`医家:医家姓名`

### 2. 分类系统
- `[[Category:中医医案]]`
- `[[Category:脾胃虚寒证]]`
- `[[Category:彭子益圆运动理论]]`
- `[[Category:方剂]]`

### 3. 模板使用
- 保持模板简洁
- 支持数据驱动
- 便于批量处理

## 开发计划

### 第一阶段（已完成）
- [x] 技能框架初始化
- [x] 基本功能定义

### 第二阶段（进行中）
- [ ] MediaWiki API封装
- [ ] 内容转换器实现
- [ ] 医案模板开发

### 第三阶段（计划中）
- [ ] 飞书文档同步
- [ ] 批量导入功能
- [ ] 用户界面优化

## 技术支持

### 问题排查
1. 检查网络连接和API访问
2. 验证用户权限
3. 查看日志文件
4. 测试简单API调用

### 联系支持
- 查看详细文档
- 提交issue
- 联系开发团队

---

**版本**: 1.0.0  
**最后更新**: 2026-02-06  
**维护者**: OpenClaw技能团队
