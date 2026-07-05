#!/bin/bash
# 环境检查脚本 - subdomain-enum skill
# 通过用户交互确定 ksubdomain 路径

set -e

echo "=== 子域名枚举环境检查 ==="
echo ""

# 颜色定义
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 1. OS 判断
echo "1. 操作系统检测"
OS_TYPE=$(uname -s 2>/dev/null || echo "Windows")
case "$OS_TYPE" in
    MINGW64_NT*|MSYS_NT*|CYGWIN_NT*)
        echo -e "   ${GREEN}✓${NC} Windows"
        IS_WINDOWS=1
        ;;
    Linux)
        echo -e "   ${GREEN}✓${NC} Linux"
        IS_WINDOWS=0
        ;;
    Darwin)
        echo -e "   ${GREEN}✓${NC} macOS"
        IS_WINDOWS=0
        ;;
    *)
        echo -e "   ${YELLOW}⚠${NC} 未知操作系统: $OS_TYPE"
        IS_WINDOWS=0
        ;;
esac
echo ""

# 2. ksubdomain 路径获取
echo "2. ksubdomain 路径"
echo "   请提供 ksubdomain 可执行文件的完整路径"
echo "   （如果未安装，输入 'skip' 跳过，后续会提供下载链接）"
echo ""
read -p "   ksubdomain 路径: " KSUBDOMAIN_PATH

# 处理用户输入
if [ "$KSUBDOMAIN_PATH" = "skip" ] || [ -z "$KSUBDOMAIN_PATH" ]; then
    echo ""
    echo -e "   ${YELLOW}⚠${NC} 跳过 ksubdomain 检查"
    echo ""
    echo "   下载链接: https://github.com/boy-hack/ksubdomain/releases/tag/v2.4.0"
    echo "   包名: KSubdomain-v2.4.0-windows-amd64.zip"
    echo "   解压后将 ksubdomain.exe 所在目录添加到 PATH，或记住完整路径"
    echo ""
    KSUBDOMAIN_VALID=0
else
    # 检查路径是否存在
    if [ -f "$KSUBDOMAIN_PATH" ] || [ -f "${KSUBDOMAIN_PATH}.exe" ]; then
        echo -e "   ${GREEN}✓${NC} ksubdomain 已找到: $KSUBDOMAIN_PATH"
        VERSION=$("$KSUBDOMAIN_PATH" --version 2>/dev/null || "${KSUBDOMAIN_PATH}.exe" --version 2>/dev/null || echo "未知")
        echo "   版本: $VERSION"
        KSUBDOMAIN_VALID=1
    else
        echo -e "   ${RED}✗${NC} 路径不存在或无法访问: $KSUBDOMAIN_PATH"
        echo ""
        echo "   请检查路径是否正确，或输入 'skip' 跳过"
        KSUBDOMAIN_VALID=0
    fi
fi
echo ""

# 3. Npcap 检查（仅 Windows）
if [ "$IS_WINDOWS" -eq 1 ]; then
    echo "3. Npcap 检查（Windows）"
    echo "   ksubdomain 需要 Npcap 来发送原始 DNS 包"
    echo ""
    read -p "   是否已安装 Npcap？(y/n): " NPCAP_INSTALLED

    if [ "$NPCAP_INSTALLED" = "y" ] || [ "$NPCAP_INSTALLED" = "Y" ]; then
        NPCAP_STATUS=$(sc query npcap 2>/dev/null | grep "STATE" || echo "")
        if echo "$NPCAP_STATUS" | grep -q "RUNNING"; then
            echo -e "   ${GREEN}✓${NC} Npcap 服务正在运行"
        else
            echo -e "   ${YELLOW}⚠${NC} Npcap 已安装但服务未运行"
            echo "   请尝试重启或手动启动 Npcap 服务"
        fi
    else
        echo ""
        echo -e "   ${RED}✗${NC} Npcap 未安装"
        echo ""
        echo "   安装指引："
        echo "   1. 下载: https://npcap.com/dist/npcap-1.88.exe"
        echo "   2. 安装时必须勾选「WinPcap API-compatible Mode」"
        echo "   3. 安装完建议重启"
        echo "   4. 验证: sc query npcap 应显示 STATE: 4 RUNNING"
    fi
    echo ""
else
    echo "3. Npcap 检查（非 Windows，跳过）"
    echo "   Linux/macOS 使用系统自带 libpcap"
    echo ""
fi

# 4. 网卡识别
echo "4. 网卡识别"
if [ "$KSUBDOMAIN_VALID" -eq 1 ]; then
    echo "   正在获取网卡信息..."
    "$KSUBDOMAIN_PATH" device 2>/dev/null || "${KSUBDOMAIN_PATH}.exe" device 2>/dev/null || echo -e "   ${YELLOW}⚠${NC} 网卡识别失败，可能需要手动指定 -e 参数"
else
    echo -e "   ${YELLOW}⚠${NC} ksubdomain 路径未提供或无效，跳过网卡识别"
fi
echo ""

# 5. 测速（可选）
echo "5. 测速（可选）"
if [ "$KSUBDOMAIN_VALID" -eq 1 ]; then
    echo "   可以运行以下命令测试网卡最大发送速度:"
    echo "   $KSUBDOMAIN_PATH test"
else
    echo -e "   ${YELLOW}⚠${NC} ksubdomain 路径未提供或无效，跳过测速"
fi
echo ""

# 汇总
echo "=== 检查汇总 ==="
echo "   ksubdomain: $([ "$KSUBDOMAIN_VALID" -eq 1 ] && echo -e "${GREEN}✓${NC}" || echo -e "${RED}✗${NC}")"
echo "   Npcap: $([ "$IS_WINDOWS" -eq 1 ] && echo -e "${GREEN}✓${NC}" || echo "非 Windows，跳过")"
echo ""

if [ "$KSUBDOMAIN_VALID" -eq 0 ]; then
    echo -e "   ${RED}⚠ ksubdomain 路径未提供，无法继续${NC}"
    echo "   请提供 ksubdomain 路径或安装后重试"
    exit 1
else
    echo -e "   ${GREEN}✓ 环境检查通过${NC}"
    echo "   ksubdomain 路径: $KSUBDOMAIN_PATH"
    exit 0
fi
