---
name: subdomain-enum
description: 子域名枚举 skill，基于 ksubdomain 无状态 DNS 爆破引擎，支持四层字典策略（A精炼 → --predict → 发行包自带 → B扩展 → C二阶），自动环境检查、泛解析过滤、CDN/IP 归属分析、HTTP 验证，输出结构化 MD 报告。
keywords: ["子域名", "subdomain", "ksubdomain", "枚举", "爆破", "DNS", "信息收集"]
allowed-tools: Bash, Read, Write, Glob
---

# 子域名枚举 Skill

基于 ksubdomain v2.4 无状态 DNS 爆破引擎的子域名枚举 skill，支持四层字典策略、自动环境检查、泛解析过滤、CDN/IP 归属分析、HTTP 验证，输出结构化 MD 报告。

## 触发条件

当用户请求子域名枚举、子域名爆破、DNS 爆破、信息收集时触发。

**参数说明**：

| 参数 | 说明 | 示例 |
|------|------|------|
| `target.com` | 目标域名（必须） | `/subdomain-enum example.com` |
| `--deep` | 深度模式，触发 C二阶字典生成 | `/subdomain-enum example.com --deep` |
| `--output <path>` | 指定报告输出路径（可选，不指定则交互式询问） | `/subdomain-enum example.com --output ./report.md` |

---

## 一、环境检查

**首先运行环境检查脚本**：

```bash
bash scripts/check_env.sh
```

脚本检查项：

| 检查项 | 通过条件 | 失败处理 |
|--------|---------|---------|
| OS 判断 | Windows/Linux/macOS | 识别失败则提示 |
| ksubdomain 路径 | 用户提供完整路径，文件存在且可执行 | 提示下载链接或用户选择跳过 |
| Npcap（仅 Windows） | 用户确认已安装，`sc query npcap` 显示 `STATE: 4 RUNNING` | 给链接 + 安装指引（强调勾选 WinPcap API-compatible Mode） |
| 网卡识别 | `ksubdomain device` 输出可用网卡 | 提示用户手动指定 `-e` |

**交互逻辑**：
- 脚本会询问用户 ksubdomain 的完整路径
- 如果用户未安装，输入 `skip` 跳过，脚本会提供下载链接
- 如果用户提供了路径，脚本会验证路径是否存在并检查版本
- Npcap 检查会询问用户是否已安装，未安装则提供安装指引

**Npcap 安装指引**（Windows 必须）：
- 下载：https://npcap.com/dist/npcap-1.88.exe
- 安装时**必须勾选**「WinPcap API-compatible Mode」
- 安装完建议重启
- 验证：`sc query npcap` 应显示 `STATE: 4 RUNNING`

---

## 二、字典策略（用户选择模式）

### 字典位置

| 字典 | 路径 | 说明 |
|------|------|------|
| A字典 | `dict/top5000.txt` | 精炼高频词根，~5000 条 |
| 自定义字典 | `dict/combo_prefixes.txt` + `dict/mask_dict.txt` | 用户自定义组合字典（132K + 49K 条） |
| 内置字典 | ksubdomain `--predict` 模式 | 不需要字典文件 |
| B字典 | OneForAll/SecLists/Sudomy | 用户本地仓库 |
| C二阶字典 | 动态生成 | 基于已发现子域的词根 |

### 字典使用顺序（用户选择）

**在环境检查通过后，询问用户选择扫描模式**：

```
请选择扫描模式：
1. 快速摸底（~30秒）
   - 仅 A字典（5000条高频词根）
   - 适合：初步了解子域分布，时间紧张时

2. 标准扫描（~5分钟）
   - A字典 + --predict 模式
   - 适合：常规信息收集，覆盖常见子域

3. 深度扫描（~15分钟）
   - A字典 + --predict + 自定义字典（combo_prefixes + mask_dict）
   - 适合：需要更全面覆盖，时间充裕时

4. 全量扫描（~30分钟+）
   - 深度扫描 + B字典（OneForAll/SecLists）
   - 适合：授权测试，不计时间成本

5. 自定义选择
   - 手动选择要运行的字典层
   - 适合：有特定需求的高级用户
```

### 各模式详细说明

#### 模式1：快速摸底（~30秒）
```
Phase 1: A字典爆破（skill 自带 ~5000 条）
  └── $KSUBDOMAIN_PATH enum -d target.com -f dict/top5000.txt -b 5m --wild-filter-mode basic -o a_result.json --oy json
```

#### 模式2：标准扫描（~5分钟）
```
Phase 1: A字典爆破（~30秒）
  └── $KSUBDOMAIN_PATH enum -d target.com -f dict/top5000.txt -b 5m --wild-filter-mode basic -o a_result.json --oy json

Phase 2: 内置字典（--predict 模式，~1-2分钟）
  └── $KSUBDOMAIN_PATH enum -d target.com --predict -b 3m --wild-filter-mode basic -o predict_result.json --oy json
```

#### 模式3：深度扫描（~15分钟）
```
Phase 1: A字典爆破（~30秒）
  └── $KSUBDOMAIN_PATH enum -d target.com -f dict/top5000.txt -b 5m --wild-filter-mode basic -o a_result.json --oy json

Phase 2: 内置字典（--predict 模式，~1-2分钟）
  └── $KSUBDOMAIN_PATH enum -d target.com --predict -b 3m --wild-filter-mode basic -o predict_result.json --oy json

Phase 3: 自定义字典（~10分钟）
  └── $KSUBDOMAIN_PATH enum -d target.com -f dict/combo_prefixes.txt -b 3m --wild-filter-mode basic -o combo_result.json --oy json
```

#### 模式4：全量扫描（~30分钟+）
```
Phase 1-3: 深度扫描（~15分钟）

Phase 4: B字典扩展（~15分钟+）
  ├── 检查本地是否有 OneForAll/SecLists/Sudomy 字典仓库
  │   ├── 有 → 直接用，跑下一轮
  │   └── 没有 → 提示用户 clone，给出命令
  └── 用户选择：跳过 / 下载后继续
```

#### 模式5：自定义选择
```
询问用户要运行哪些字典层：
  □ A字典（5000条，~30秒）
  □ --predict 模式（~1-2分钟）
  □ 自定义字典（combo_prefixes + mask_dict，~10分钟）
  □ B字典（OneForAll/SecLists，~15分钟+）
  □ C二阶字典（--deep，基于已发现结果生成）
```

### 输出路径选择（Phase 1.5）

在选择扫描模式后，如果用户未通过 `--output` 参数指定报告路径，则询问：

```
报告保存到哪里？
1. 默认路径（{domain}_subdomain_report.md）
2. 自定义路径

请选择 [1]: 
```

**交互逻辑**：
- 用户直接回车或输入 `1` → 使用默认路径 `{domain}_subdomain_report.md`
- 用户输入 `2` → 进一步询问：
  ```
  请输入报告保存路径（如 ./reports/scan.md）:
  ```
  用户输入完整路径后确认
- 路径校验：检查目录是否存在，不存在则提示用户确认是否创建

---

### C二阶字典生成（--deep 模式）

当用户指定 `--deep` 时，运行字典生成脚本：

```bash
bash scripts/dict_gen.sh <discovered_domains.txt>
```

**生成逻辑**：

1. 从已发现子域列表提取词根（去掉域名后缀，提取子域前缀）
2. 生成变体：
   - {词根}-{场景词} → pay-test, pay-dev, pay-bak, pay-old
   - {场景词}-{词根} → test-pay, dev-pay, bak-pay
   - {词根}-{词根} → pay-member, admin-pay（只做一次，不做全排列）
   - 连接符变体 → pay-api, pay_api, pay.api, payapi
   - 版本号变体 → pay-v1, pay-v2, pay-beta
3. 去重 + 输出字典文件

**场景词库**（固定小表，~30 个）：
```
test, dev, staging, uat, beta, prod, pre, demo, sandbox,
old, new, tmp, backup, bak, v1, v2, v3,
api, admin, web, app, mobile, pc, m,
db, cache, log, monitor
```

**连接符**：`-`、`_`、`.`、无分隔符，四种都试。

---

## 三、ksubdomain 执行参数

### 参数决策表

| 参数 | 决策逻辑 |
|------|---------|
| `-d` | 从用户输入获取目标域名 |
| `-f` | 根据当前 Step 选择对应字典 |
| `-b` | **自动**，根据字典大小映射（见下表） |
| `--wild-filter-mode` | **默认 `basic`** |
| `--predict` | Step 2 专用 |
| `--ns` | **不启用**，用户需要时再启用 |
| `--retry` | **默认 3** |
| `--timeout` | **Claude 自定**，确保能解析到 A 记录 |
| `-o` / `--oy` | **两份都要**（json + txt） |
| `-e` | 自动识别，失败时手动指定 |

### 带宽 `-b` 自动映射

| 字典规模 | 推荐 `-b` | 预计耗时 |
|---------|:---------:|---------|
| A字典（5000） | `5m` | ~30 秒 |
| --predict | `3m` | ~1-2 分钟 |
| 发行包自带（132K） | `3m` | ~3 分钟 |
| B字典（OneForAll 95K） | `3m` | ~3 分钟 |
| C二阶字典 | `3m` | 取决于生成数量 |
| 大字典（88万+） | `1-2m` | ~25 分钟 |

### 泛解析过滤策略

```
1. 默认 --wild-filter-mode basic

2. 结果异常检测
   ├── 命中率 > 80% → 提示用户："结果异常多，可能是泛解析，建议用 advanced"
   └── 用户选择：继续用 basic / 换 advanced / 停止

3. ACM 泛解析过滤
   └── 后处理：过滤掉 CNAME 含 acm-validations.aws 的记录
```

### 输出格式

每轮爆破输出两份文件：
- `result.json` — 供脚本解析（含 CNAME 链、TTL 等字段）
- `result.txt` — 供人类阅读

---

## 四、CNAME/CDN 分析逻辑

### CNAME 特征匹配（轻量，不依赖外部查询）

| CNAME 特征 | 判断 |
|------------|------|
| 包含 `cdn`、`cdnhwc`、`cloudfront`、`akamai`、`fastly`、`cloudflare` | CDN 节点 |
| 不包含这些特征 | 可能是源站 |

### IP 归属判断（需要 whois 查询）

```bash
whois <IP>
```

| OrgName 特征 | 判断 |
|-------------|------|
| Cloudflare / Akamai / Fastly | CDN 节点 |
| 阿里云 / 腾讯云 / 华为云（通用段） | 大概率 CDN |
| 华为云-某区域段（如 ZA-CLOUDS） | 可能源站 |
| 某某数据中心 / IDC 提供商 | 高概率源站 |
| 目标公司名称直接出现 | 确认源站 |

### 输出

- 每个子域的 CDN 状态（是/否/未知）
- CDN 厂商分布统计
- 无 CDN 子域列表（可直接打源站）

---

## 五、HTTP 验证层

### 工具选择

| 工具 | 必需性 | 说明 |
|------|:------:|------|
| curl | ✅ 必须 | 系统自带，无依赖 |
| httpx | ❓ 可选 | 批量 + Title 提取，提示用户安装 |

### 验证内容

- 状态码（200/301/403/401/500）
- Title（从 `<title>` 标签提取）
- 响应头（Server、X-Powered-By 等）

### 验证命令

**curl 验证**（必须）：

```bash
curl -s -o /dev/null -w "%{http_code}" -L --max-time 10 https://<subdomain>
curl -s -L --max-time 10 https://<subdomain> | grep -o '<title>[^<]*</title>'
```

**httpx 验证**（可选，提示用户安装）：

```bash
httpx -l subdomains.txt -title -status-code -o http_result.json
```

### 并发控制

- curl：顺序执行（慢但稳）
- httpx：`-t` 参数控制并发

---

## 六、输出报告

### 生成报告

```bash
bash scripts/report_gen.sh <domain> <ksubdomain_result> <http_result>
```

### 报告结构

```markdown
# <domain> 子域名扫描报告

## 总览

| 分类 | 数量 |
|------|------|
| DNS 可解析 | N |
| HTTP 存活 (200) | N |
| 403/401（可能管理后台） | N |
| 无 Web 服务 | N |
| CDN 节点 | N |
| 非 CDN（可打源站） | N |

## 高优先级（管理后台 / 测试环境 / 无 CDN）

| 子域名 | IP | CNAME | 状态码 | Title | CDN | 标签 |
|--------|------|-------|--------|-------|-----|------|

## 中优先级（有 Web 但有 CDN）

| 子域名 | IP | CNAME | 状态码 | Title | CDN | 标签 |
|--------|------|-------|--------|-------|-----|------|

## 低优先级（无 Web 服务）

| 子域名 | IP | CNAME | 说明 |
|--------|------|-------|------|

## CDN 分析

| CDN 厂商 | 子域数 | 代表子域 |
|----------|--------|---------|

## IP 归属汇总

| IP | OrgName | AS | 子域数 | 判断 |
|----|---------|------|--------|------|
```

---

## 七、完整工作流

```
用户：/subdomain-enum target.com [--deep]

Phase 0: 环境检查（用户交互）
  └── bash scripts/check_env.sh
      ├── 用户提供 ksubdomain 路径
      ├── 用户确认 Npcap 状态
      └── 输出: KSUBDOMAIN_PATH（供后续使用）

Phase 1: 选择扫描模式（用户交互）
  └── 询问用户选择扫描模式：
      ├── 模式1: 快速摸底（~30秒）- 仅 A字典
      ├── 模式2: 标准扫描（~5分钟）- A字典 + --predict
      ├── 模式3: 深度扫描（~15分钟）- A字典 + --predict + 发行包自带字典
      ├── 模式4: 全量扫描（~30分钟+）- 深度 + B字典
      └── 模式5: 自定义选择 - 手动选择字典层

Phase 1.5: 输出路径（用户交互）
  └── 询问用户报告保存位置：
      ├── 选项1: 使用默认路径（{domain}_subdomain_report.md）
      └── 选项2: 自定义路径（用户输入完整路径，如 ./reports/scan.md）
  └── 如果用户未通过 --output 参数指定路径，则执行此交互
  └── 如果用户已通过 --output 指定路径，跳过此步骤

Phase 2: 执行爆破（根据用户选择）
  ├── 模式1: 仅 A字典
  │   └── $KSUBDOMAIN_PATH enum -d target.com -f dict/top5000.txt -b 5m --wild-filter-mode basic -o a_result.json --oy json
  │
  ├── 模式2: A字典 + --predict
  │   ├── A字典爆破
  │   └── --predict 模式
  │
  ├── 模式3: A字典 + --predict + 自定义字典
  │   ├── A字典爆破
  │   ├── --predict 模式
  │   └── combo_prefixes.txt 爆破
  │
  ├── 模式4: 全量扫描
  │   ├── 深度扫描所有字典层
  │   └── B字典扩展（OneForAll/SecLists）
  │
  └── 模式5: 自定义
      └── 用户选择的字典层

Phase 3: C二阶字典（--deep 模式，可选）
  ├── 如果用户指定了 --deep
  ├── 合并前几步结果，提取词根
  └── bash scripts/dict_gen.sh merged_domains.txt
  └── $KSUBDOMAIN_PATH enum -d target.com -f c_dict.txt -b 3m --wild-filter-mode basic -o c_result.json --oy json

Phase 4: 合并去重 + verify 验证
  ├── 合并所有结果文件，去重
  └── $KSUBDOMAIN_PATH verify -f all_domains.txt -o final.json --oy json

Phase 5: CNAME/CDN 分析
  ├── 解析 CNAME 链，判断 CDN
  └── whois IP，判断归属

Phase 6: HTTP 验证
  ├── curl 逐个验证状态码 + Title
  └── （可选）httpx 批量验证

Phase 7: 生成报告
  └── bash scripts/report_gen.sh target.com final.json http_result.json [output_path]
      ├── 如果用户通过 --output 参数指定了路径，使用该路径
      ├── 如果用户在 Phase 1.5 交互中选择了自定义路径，使用该路径
      └── 否则使用默认路径: {domain}_subdomain_report.md

Phase 8: 输出
  ├── 展示报告摘要
  └── 报告文件路径
```

---

## 八、注意事项

1. **仅用于授权测试**，未经授权对他人域名爆破可能涉及法律风险
2. **必须加 `--wild-filter-mode`**，否则泛解析产生大量假阳性
3. **控制 `-b` 带宽**，公网测试用 `2m`~`5m`
4. **大字典分批跑**，超过 100 万条建议拆分
5. **先用小字典摸底**，拿到结果后再决定是否需要更大字典
6. **Windows 必须以管理员权限运行**（裸包发送需要 raw socket 权限）
