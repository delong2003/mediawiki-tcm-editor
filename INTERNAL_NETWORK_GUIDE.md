# 内部网络使用指南

## 问题概述

您的 MediaWiki 站点位于内部网络：
- 域名: `wiki.example.com`
- 解析IP: `your-wiki-host` (私有地址)
- 外部服务器无法直接访问

## 解决方案

### 方案一：在内部网络机器上运行（推荐）

#### 步骤1：准备内部网络环境
```bash
# 1. 选择一台能访问 wiki.example.com 的机器
# 2. 验证网络连通性
ping wiki.example.com
curl -I https://wiki.example.com/mediawiki

# 3. 确保已安装必要软件
sudo apt-get update
sudo apt-get install -y curl jq nodejs npm git
```

#### 步骤2：获取技能文件
```bash
# 方法A：从当前服务器复制（如果内部网络可访问）
scp -r root@当前服务器IP:/root/.openclaw/workspace/mediawiki-editor .

# 方法B：从GitHub下载（如果已上传）
git clone https://github.com/your-repo/mediawiki-editor.git
cd mediawiki-editor

# 方法C：手动复制文件（通过U盘等方式）
```

#### 步骤3：配置环境
```bash
cd mediawiki-editor

# 加载配置
source config/mediawiki-config-example.sh

# 或手动设置环境变量
export MEDIAWIKI_URL="https://wiki.example.com/mediawiki"
export MEDIAWIKI_USERNAME="your_username"
export MEDIAWIKI_PASSWORD="your_password"
export MEDIAWIKI_API_PATH="/w/api.php"
```

#### 步骤4：安装依赖
```bash
npm install
```

#### 步骤5：测试连接
```bash
# 运行增强版测试脚本
./scripts/mediawiki-api-v2.sh test
```

### 方案二：通过SSH隧道访问

如果内部网络有SSH网关：

#### 建立SSH隧道
```bash
# 从外部服务器建立隧道到内部网络
ssh -L 8080:wiki.example.com:443 user@内部网关IP

# 在新终端中配置使用隧道
export MEDIAWIKI_URL="http://localhost:8080/mediawiki"
export MEDIAWIKI_USERNAME="your_username"
export MEDIAWIKI_PASSWORD="your_password"

# 测试连接
./scripts/mediawiki-api-v2.sh test
```

### 方案三：VPN访问

如果内部网络提供VPN：

1. 连接VPN到内部网络
2. 配置环境变量指向内部地址
3. 运行脚本测试

## 详细测试流程

### 1. 网络连通性测试
```bash
# 测试域名解析
nslookup wiki.example.com

# 测试HTTP访问
curl -I https://wiki.example.com/mediawiki/w/api.php

# 测试API响应
curl "https://wiki.example.com/mediawiki/w/api.php?action=query&meta=siteinfo&format=json"
```

### 2. MediaWiki API测试
```bash
# 使用增强版脚本
./scripts/mediawiki-api-v2.sh diagnose
./scripts/mediawiki-api-v2.sh test
```

### 3. 内容转换测试（无需网络）
```bash
# 测试医案转换
node scripts/converter.js medical_case examples/medical_case_example.json

# 测试方剂转换
node scripts/converter.js prescription examples/prescription_example.json

# 测试理论转换
node scripts/converter.js theory examples/theory_example.json

# 测试Markdown转换
node scripts/converter.js markdown examples/test.md
```

## 完整使用示例

### 示例1：创建医案页面
```bash
# 1. 准备医案数据（JSON格式）
cat > my_case.json << 'EOF'
{
  "title": "医案:2026-02-06-气郁久痢",
  "patient": "女，39岁",
  "chief_complaint": "气郁久痢，元阳下陷",
  "symptoms": ["泄泻不觉", "胸满", "食纳很差", "身体瘦消"],
  "prescription": "补中益气汤合真人养脏汤加减",
  "effect": "1剂泻止",
  "doctor": "戴益生",
  "clinical_manifestation": "详细临床表现...",
  "pathogenesis_analysis": "病机分析...",
  "categories": ["中医医案", "脾胃虚寒证"]
}
EOF

# 2. 转换为MediaWiki格式
content=$(node scripts/converter.js medical_case my_case.json)

# 3. 上传到MediaWiki
./scripts/mediawiki-api-v2.sh edit_page "医案:2026-02-06-气郁久痢" "$content" "新增中医医案"
```

### 示例2：批量导入医案
```bash
#!/bin/bash
# batch_import.sh

# 加载配置
source config/mediawiki-config-example.sh

# 遍历cases目录下的所有医案文件
for case_file in cases/*.json; do
    echo "处理: $case_file"
    
    # 提取页面标题
    title=$(jq -r '.title' "$case_file")
    
    # 转换为MediaWiki格式
    content=$(node scripts/converter.js medical_case "$case_file")
    
    # 上传到MediaWiki
    result=$(./scripts/mediawiki-api-v2.sh edit_page "$title" "$content" "批量导入医案")
    
    if [ "$result" = "success" ]; then
        echo "✓ 成功导入: $title"
    else
        echo "✗ 导入失败: $title"
    fi
    
    # 避免请求过快
    sleep 2
done
```

### 示例3：从飞书文档同步（扩展功能）
```bash
#!/bin/bash
# sync_feishu.sh - 同步飞书文档到MediaWiki

# 1. 获取飞书文档列表
# 2. 转换为MediaWiki格式
# 3. 上传到MediaWiki

# 注：需要先实现飞书API集成
```

## 故障排除

### 常见问题1：网络连接失败
```
错误: 网络错误，无法连接
```

**解决方案:**
1. 确认在内部网络中运行
2. 检查防火墙设置
3. 验证域名解析
4. 测试HTTPS访问

### 常见问题2：认证失败
```
错误: 登录失败: 用户名或密码错误
```

**解决方案:**
1. 检查用户名是否正确（your_username，注意大小写）
2. 验证密码是否正确
3. 确认用户有编辑权限

### 常见问题3：API路径错误
```
错误: 404 Not Found
```

**解决方案:**
1. 检查MEDIAWIKI_API_PATH设置
2. 确认MediaWiki安装路径
3. 测试API端点访问

### 常见问题4：权限不足
```
错误: 编辑权限不足
```

**解决方案:**
1. 确认your_username用户有编辑权限
2. 检查用户组设置
3. 验证页面保护状态

## 自动化部署

### 使用Docker容器
```dockerfile
FROM node:18-alpine

WORKDIR /app

# 复制技能文件
COPY . .

# 安装依赖
RUN npm install

# 设置环境变量
ENV MEDIAWIKI_URL=https://wiki.example.com/mediawiki
ENV MEDIAWIKI_USERNAME=your_username
ENV MEDIAWIKI_PASSWORD=your_password

# 启动脚本
CMD ["sh", "-c", "./scripts/mediawiki-api-v2.sh test"]
```

### 使用系统服务
```bash
# 创建系统服务文件 /etc/systemd/system/mediawiki-editor.service
[Unit]
Description=MediaWiki Editor Service
After=network.target

[Service]
Type=oneshot
EnvironmentFile=/etc/mediawiki-editor.conf
WorkingDirectory=/opt/mediawiki-editor
ExecStart=/opt/mediawiki-editor/scripts/batch_import.sh
User=mediawiki

[Install]
WantedBy=multi-user.target
```

## 安全建议

### 1. 密码管理
- 不要硬编码密码在脚本中
- 使用环境变量或配置文件
- 定期更新密码

### 2. 权限控制
- 为your_username用户分配最小必要权限
- 使用bot账户而非个人账户
- 记录所有编辑操作

### 3. 数据备份
- 定期备份医案数据
- 导出MediaWiki页面
- 版本控制配置文件

## 性能优化

### 批量处理优化
```bash
# 使用并行处理
parallel -j 4 './scripts/mediawiki-api-v2.sh edit_page "{}"' ::: titles.txt

# 使用缓存机制
cache_dir="./cache"
mkdir -p "$cache_dir"
```

### 网络优化
```bash
# 调整超时设置
export MEDIAWIKI_TIMEOUT=60

# 启用压缩
export MEDIAWIKI_COMPRESS=true
```

## 监控与日志

### 启用详细日志
```bash
# 设置调试模式
export DEBUG=1
./scripts/mediawiki-api-v2.sh test 2>&1 | tee debug.log
```

### 监控脚本
```bash
#!/bin/bash
# monitor.sh - 监控MediaWiki编辑器状态

log_file="/var/log/mediawiki-editor.log"
error_count=$(grep -c "ERROR" "$log_file" 2>/dev/null || echo "0")

if [ "$error_count" -gt 10 ]; then
    echo "警告: MediaWiki编辑器错误过多" | mail -s "MediaWiki监控告警" admin@example.com
fi
```

## 联系支持

如遇问题，请提供以下信息：

1. **环境信息**
   - 操作系统版本
   - Node.js版本
   - 网络环境

2. **错误日志**
   - 完整错误信息
   - 调试日志文件
   - 网络诊断结果

3. **配置信息**
   - MediaWiki版本
   - API路径
   - 用户权限设置

## 更新日志

### v2.0 (2026-02-06)
- 用户名更新为 your_username
- 增强网络诊断功能
- 改进错误处理机制
- 添加内部网络使用指南

### v1.0 (2026-02-06)
- 初始版本发布
- 基础API功能
- 内容转换器
- 模板系统