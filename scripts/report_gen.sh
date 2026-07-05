#!/bin/bash
# 报告生成脚本 - subdomain-enum skill
# 汇总 ksubdomain 结果 + HTTP 验证结果，输出 MD 报告

set -e

# 检查参数
if [ $# -lt 2 ]; then
    echo "用法: $0 <domain> <ksubdomain_result.json> [http_result.json] [output_path]"
    echo "  domain - 目标域名"
    echo "  ksubdomain_result.json - ksubdomain 验证结果（含 CNAME 链 + IP）"
    echo "  http_result.json - HTTP 验证结果（可选，含状态码 + Title）"
    echo "  output_path - 报告输出路径（可选，默认: {domain}_subdomain_report.md）"
    exit 1
fi

DOMAIN="$1"
KSUBDOMAIN_RESULT="$2"
HTTP_RESULT="${3:-}"
OUTPUT_PATH="${4:-}"

# 检查输入文件
if [ ! -f "$KSUBDOMAIN_RESULT" ]; then
    echo "错误: ksubdomain 结果文件不存在: $KSUBDOMAIN_RESULT"
    exit 1
fi

echo "=== 生成子域名扫描报告 ==="
echo "目标域名: $DOMAIN"
echo "ksubdomain 结果: $KSUBDOMAIN_RESULT"
echo "HTTP 结果: ${HTTP_RESULT:-无}"
echo ""

# 输出报告文件
if [ -n "$OUTPUT_PATH" ]; then
    REPORT_FILE="$OUTPUT_PATH"
else
    REPORT_FILE="${DOMAIN}_subdomain_report.md"
fi
echo "报告输出: $REPORT_FILE"
echo ""

# 1. 解析 ksubdomain 结果
echo "1. 解析 ksubdomain 结果..."
TEMP_DIR=$(mktemp -d)

# 提取域名、CNAME 链、IP
# 假设 ksubdomain 结果格式: domain => CNAME chain => IP
# 或者 JSON 格式
if [[ "$KSUBDOMAIN_RESULT" == *.json ]]; then
    # JSON 格式处理
    # 这里简化处理，实际应该用 jq 解析
    echo "   JSON 格式，需要 jq 解析"
    # 临时方案：假设 JSON 是简单的域名列表
    cat "$KSUBDOMAIN_RESULT" | grep -o '"domain":"[^"]*"' | cut -d'"' -f4 > "$TEMP_DIR/domains.txt" 2>/dev/null || true
else
    # TXT 格式处理
    # 提取域名（=> 分隔的第一部分）
    cut -d'>' -f1 "$KSUBDOMAIN_RESULT" | sed 's/=$//' | sed 's/^ *//' > "$TEMP_DIR/domains.txt"
fi

TOTAL_DOMAINS=$(wc -l < "$TEMP_DIR/domains.txt")
echo "   总域名数: $TOTAL_DOMAINS"
echo ""

# 2. CDN 判断
echo "2. CDN 判断..."
CDN_COUNT=0
NO_CDN_COUNT=0

# 创建 CDN 列表
> "$TEMP_DIR/cdn_domains.txt"
> "$TEMP_DIR/no_cdn_domains.txt"

while IFS= read -r domain; do
    # 检查 CNAME 是否包含 CDN 特征
    if grep -q "$domain" "$KSUBDOMAIN_RESULT" | grep -qE "cdn|cloudfront|akamai|fastly|cloudflare|cdnhwc"; then
        echo "$domain" >> "$TEMP_DIR/cdn_domains.txt"
        CDN_COUNT=$((CDN_COUNT + 1))
    else
        echo "$domain" >> "$TEMP_DIR/no_cdn_domains.txt"
        NO_CDN_COUNT=$((NO_CDN_COUNT + 1))
    fi
done < "$TEMP_DIR/domains.txt"

echo "   CDN 节点: $CDN_COUNT"
echo "   非 CDN: $NO_CDN_COUNT"
echo ""

# 3. 合并 HTTP 验证结果（如果有）
echo "3. HTTP 验证结果..."
if [ -n "$HTTP_RESULT" ] && [ -f "$HTTP_RESULT" ]; then
    echo "   合并 HTTP 验证结果..."
    # 这里需要根据实际 HTTP 结果格式解析
    # 简化处理：假设 HTTP 结果是 JSON 格式
    STATUS_200=0
    STATUS_403=0
    STATUS_401=0
    STATUS_500=0
    STATUS_OTHER=0

    # 统计状态码（需要 jq 或 grep）
    echo "   HTTP 验证结果需要进一步解析"
else
    echo "   无 HTTP 验证结果"
    STATUS_200=0
    STATUS_403=0
    STATUS_401=0
    STATUS_500=0
    STATUS_OTHER=0
fi
echo ""

# 4. 生成报告
echo "4. 生成报告..."
cat > "$REPORT_FILE" << EOF
# $DOMAIN 子域名扫描报告

## 总览

| 分类 | 数量 |
|------|------|
| DNS 可解析 | $TOTAL_DOMAINS |
| HTTP 存活 (200) | $STATUS_200 |
| 403/401（可能管理后台） | $(($STATUS_403 + $STATUS_401)) |
| 无 Web 服务 | $STATUS_OTHER |
| CDN 节点 | $CDN_COUNT |
| 非 CDN（可打源站） | $NO_CDN_COUNT |

## 高优先级（管理后台 / 测试环境 / 无 CDN）

| 子域名 | IP | CNAME | 状态码 | Title | CDN | 标签 |
|--------|------|-------|--------|-------|-----|------|
EOF

# 这里需要根据实际数据填充表格
# 简化处理：列出无 CDN 的域名
if [ -s "$TEMP_DIR/no_cdn_domains.txt" ]; then
    head -20 "$TEMP_DIR/no_cdn_domains.txt" | while IFS= read -r domain; do
        echo "| $domain | - | - | - | - | ❌ | - |" >> "$REPORT_FILE"
    done
fi

cat >> "$REPORT_FILE" << EOF

## 中优先级（有 Web 但有 CDN）

| 子域名 | IP | CNAME | 状态码 | Title | CDN | 标签 |
|--------|------|-------|--------|-------|-----|------|
EOF

# 列出有 CDN 的域名
if [ -s "$TEMP_DIR/cdn_domains.txt" ]; then
    head -20 "$TEMP_DIR/cdn_domains.txt" | while IFS= read -r domain; do
        echo "| $domain | - | - | - | - | ✅ | - |" >> "$REPORT_FILE"
    done
fi

cat >> "$REPORT_FILE" << EOF

## 低优先级（无 Web 服务）

| 子域名 | IP | CNAME | 说明 |
|--------|------|-------|------|

## CDN 分析

| CDN 厂商 | 子域数 | 代表子域 |
|----------|--------|---------|

## IP 归属汇总

| IP | OrgName | AS | 子域数 | 判断 |
|----|---------|------|--------|------|
EOF

# 5. 清理临时文件
rm -rf "$TEMP_DIR"

echo "   报告已生成: $REPORT_FILE"
echo ""

echo "=== 完成 ==="
echo "报告文件: $REPORT_FILE"
