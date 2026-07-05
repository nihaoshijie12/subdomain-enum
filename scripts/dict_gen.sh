#!/bin/bash
# C二阶字典生成脚本 - subdomain-enum skill
# 从已发现子域提取词根，生成变体字典

set -e

# 检查参数
if [ $# -lt 1 ]; then
    echo "用法: $0 <discovered_domains.txt> [output_dict.txt]"
    echo "  discovered_domains.txt - 已发现子域列表（每行一个完整域名）"
    echo "  output_dict.txt - 输出字典文件（默认: c_dict.txt）"
    exit 1
fi

INPUT_FILE="$1"
OUTPUT_FILE="${2:-c_dict.txt}"

# 检查输入文件
if [ ! -f "$INPUT_FILE" ]; then
    echo "错误: 输入文件不存在: $INPUT_FILE"
    exit 1
fi

echo "=== C二阶字典生成 ==="
echo "输入文件: $INPUT_FILE"
echo "输出文件: $OUTPUT_FILE"
echo ""

# 场景词库（固定小表，~30 个）
SCENE_WORDS=(
    test dev staging uat beta prod pre demo sandbox
    old new tmp backup bak v1 v2 v3
    api admin web app mobile pc m
    db cache log monitor
)

# 连接符
CONNECTORS=("" "-" "_" ".")

# 1. 从输入文件提取词根
echo "1. 提取词根..."
# 去掉域名后缀，提取子域前缀
# 例如: pay.target.com -> pay
#        api.target.com -> api
#        admin.test.target.com -> admin.test（保留多级子域的第一级）
DOMAIN_ROOTS=()
while IFS= read -r line; do
    # 去掉注释和空行
    [[ "$line" =~ ^#.*$ || -z "$line" ]] && continue

    # 提取子域前缀（去掉根域名）
    # 假设输入格式是: subdomain.root.tld
    prefix=$(echo "$line" | sed -E 's/\.[^.]+\.[^.]+$//' | sed -E 's/\.[^.]+$//')

    # 如果有多级子域，只取第一级
    first_level=$(echo "$prefix" | cut -d'.' -f1)

    # 过滤掉空的和太长的（超过20字符）
    if [ -n "$first_level" ] && [ ${#first_level} -le 20 ]; then
        DOMAIN_ROOTS+=("$first_level")
    fi
done < "$INPUT_FILE"

# 去重
DOMAIN_ROOTS=($(printf '%s\n' "${DOMAIN_ROOTS[@]}" | sort -u))
echo "   提取到 ${#DOMAIN_ROOTS[@]} 个词根"
echo ""

# 2. 生成变体
echo "2. 生成变体..."
TEMP_FILE=$(mktemp)

# 模式1: {词根}-{场景词}
for root in "${DOMAIN_ROOTS[@]}"; do
    for scene in "${SCENE_WORDS[@]}"; do
        for connector in "${CONNECTORS[@]}"; do
            echo "${root}${connector}${scene}" >> "$TEMP_FILE"
        done
    done
done

# 模式2: {场景词}-{词根}
for root in "${DOMAIN_ROOTS[@]}"; do
    for scene in "${SCENE_WORDS[@]}"; do
        for connector in "${CONNECTORS[@]}"; do
            echo "${scene}${connector}${root}" >> "$TEMP_FILE"
        done
    done
done

# 模式3: {词根}-{词根}（只做一次，不做全排列）
for i in "${!DOMAIN_ROOTS[@]}"; do
    for j in "${!DOMAIN_ROOTS[@]}"; do
        # 只做一次组合（i < j）
        if [ "$i" -lt "$j" ]; then
            root1="${DOMAIN_ROOTS[$i]}"
            root2="${DOMAIN_ROOTS[$j]}"
            for connector in "${CONNECTORS[@]}"; do
                echo "${root1}${connector}${root2}" >> "$TEMP_FILE"
                echo "${root2}${connector}${root1}" >> "$TEMP_FILE"
            done
        fi
    done
done

# 模式4: 版本号变体（v1, v2, v3）
VERSIONS=("v1" "v2" "v3" "v4" "v5" "v6" "v7" "v8" "v9" "v10")
for root in "${DOMAIN_ROOTS[@]}"; do
    for version in "${VERSIONS[@]}"; do
        for connector in "${CONNECTORS[@]}"; do
            echo "${root}${connector}${version}" >> "$TEMP_FILE"
        done
    done
done

echo "   生成变体完成"
echo ""

# 3. 去重 + 输出
echo "3. 去重 + 输出..."
sort -u "$TEMP_FILE" > "$OUTPUT_FILE"
rm "$TEMP_FILE"

TOTAL=$(wc -l < "$OUTPUT_FILE")
echo "   输出字典: $OUTPUT_FILE ($TOTAL 条)"
echo ""

echo "=== 完成 ==="
