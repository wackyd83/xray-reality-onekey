#!/bin/bash
# ============================================================
# Xray VLESS+Reality 一键安装脚本
# 适用系统: Ubuntu 20.04 / 22.04 / 24.04 (全新安装)
# 协议: VLESS + Reality + xtls-rprx-vision
# ============================================================

set -e

# ─── 颜色定义 ───────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_info()  { echo -e "${BLUE}[INFO]${NC} $1"; }
print_ok()    { echo -e "${GREEN}[OK]${NC} $1"; }
print_warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
print_err()   { echo -e "${RED}[ERROR]${NC} $1"; }

# ─── 检查 root ──────────────────────────────────────────────
if [[ $EUID -ne 0 ]]; then
    print_err "请以 root 身份运行此脚本: sudo bash $0"
    exit 1
fi

# ─── 欢迎 ───────────────────────────────────────────────────
clear
echo ""
echo "======================================================"
echo "    Xray VLESS+Reality 一键安装脚本"
echo "======================================================"
echo ""

# ─── 用户输入 ──────────────────────────────────────────────
read -p "$(echo -e "${YELLOW}请输入代理端口 (例如 26608): ${NC}")" XRAY_PORT
while [[ -z "$XRAY_PORT" || ! "$XRAY_PORT" =~ ^[0-9]+$ || "$XRAY_PORT" -lt 1 || "$XRAY_PORT" -gt 65535 ]]; do
    print_err "端口必须为 1-65535 之间的数字"
    read -p "$(echo -e "${YELLOW}请输入代理端口: ${NC}")" XRAY_PORT
done

read -p "$(echo -e "${YELLOW}请输入伪装网站域名 (例如 www.microsoft.com): ${NC}")" DEST_DOMAIN
while [[ -z "$DEST_DOMAIN" ]]; do
    print_err "域名不能为空"
    read -p "$(echo -e "${YELLOW}请输入伪装网站域名: ${NC}")" DEST_DOMAIN
done

read -p "$(echo -e "${YELLOW}额外伪装域名 (逗号分隔，可选，默认: www.apple.com,www.bing.com): ${NC}")" EXTRA_DOMAINS
if [[ -z "$EXTRA_DOMAINS" ]]; then
    EXTRA_DOMAINS="www.apple.com,www.bing.com"
fi

# ─── 生成 UUID 和 Reality 密钥 ────────────────────────────
print_info "正在生成 UUID 和 Reality 密钥对..."

# 方法1: 用系统自带的 uuidgen（优先）
if command -v uuidgen &>/dev/null; then
    UUID=$(uuidgen)
else
    UUID=$(cat /proc/sys/kernel/random/uuid 2>/dev/null || echo "")
fi
# 如果都没生成成功，用 openssl 或 Python 兜底
if [[ -z "$UUID" || ${#UUID} -lt 32 ]]; then
    if command -v python3 &>/dev/null; then
        UUID=$(python3 -c "import uuid; print(uuid.uuid4())")
    elif command -v python &>/dev/null; then
        UUID=$(python -c "import uuid; print(uuid.uuid4())")
    else
        UUID=$(cat /proc/sys/kernel/random/uuid 2>/dev/null || echo "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx")
    fi
fi

# ─── 检测是否已有 Docker ──────────────────────────────────
INSTALL_DOCKER=false
if ! command -v docker &>/dev/null; then
    INSTALL_DOCKER=true
fi

# ─── 生成 Reality 密钥 ───────────────────────────────────
# 先尝试用 Docker（如果已有 Docker），否则用纯工具
REALITY_PRIVATE_KEY=""
REALITY_PUBLIC_KEY=""

if command -v docker &>/dev/null; then
    print_info "正在通过 Docker 生成 Reality 密钥对..."
    KEY_OUTPUT=$(docker run --rm teddysun/xray xray x25519 2>/dev/null || true)
    if [[ -n "$KEY_OUTPUT" ]]; then
        REALITY_PRIVATE_KEY=$(echo "$KEY_OUTPUT" | grep -oP 'Private key:\s*\K\S+')
        REALITY_PUBLIC_KEY=$(echo "$KEY_OUTPUT"  | grep -oP 'Public key:\s*\K\S+')
    fi
fi

# 如果 Docker 方式失败，用 Python 生成密钥
if [[ -z "$REALITY_PRIVATE_KEY" ]]; then
    print_info "正在通过 Python 生成 Reality 密钥对..."
    # 安装纯 Python 的 curve25519 库
    if ! python3 -c "import curve25519" 2>/dev/null; then
        pip3 install curve25519-donna 2>/dev/null || true
    fi

    # 用 Xray 官方方法：先拉 xray 镜像但不用 docker
    # 下载 xray 二进制临时生成密钥
    print_info "正在下载 Xray 二进制文件生成密钥..."
    TMP_DIR=$(mktemp -d)
    cd "$TMP_DIR"
    LATEST_URL=$(curl -sL https://api.github.com/repos/XTLS/Xray-core/releases/latest | grep 'browser_download_url.*linux-64"' | head -1 | cut -d'"' -f4)
    if [[ -n "$LATEST_URL" ]]; then
        wget -q "$LATEST_URL" -O xray.zip 2>/dev/null || curl -sL "$LATEST_URL" -o xray.zip
        if [[ -f xray.zip ]]; then
            unzip -q xray.zip -d xray-bin 2>/dev/null || true
            if [[ -f xray-bin/xray ]]; then
                chmod +x xray-bin/xray
                KEY_OUTPUT=$(./xray-bin/xray x25519 2>/dev/null || true)
                if [[ -n "$KEY_OUTPUT" ]]; then
                    REALITY_PRIVATE_KEY=$(echo "$KEY_OUTPUT" | grep -oP 'Private key:\s*\K\S+')
                    REALITY_PUBLIC_KEY=$(echo "$KEY_OUTPUT"  | grep -oP 'Public key:\s*\K\S+')
                fi
            fi
        fi
    fi
    cd /
    rm -rf "$TMP_DIR"
fi

# 最终兜底
if [[ -z "$REALITY_PRIVATE_KEY" ]]; then
    print_info "正在通过 Docker 镜像密钥工具生成..."
    docker pull teddysun/xray &>/dev/null || true
    KEY_OUTPUT=$(docker run --rm teddysun/xray xray x25519 2>/dev/null || true)
    if [[ -n "$KEY_OUTPUT" ]]; then
        REALITY_PRIVATE_KEY=$(echo "$KEY_OUTPUT" | grep -oP 'Private key:\s*\K\S+')
        REALITY_PUBLIC_KEY=$(echo "$KEY_OUTPUT"  | grep -oP 'Public key:\s*\K\S+')
    fi
fi

if [[ -z "$REALITY_PRIVATE_KEY" ]]; then
    print_err "Reality 密钥生成失败，请手动运行: docker run --rm teddysun/xray xray x25519"
    exit 1
fi

print_ok "UUID 生成成功: $UUID"
print_ok "Reality 密钥对生成成功"

# ─── 解析伪装域名列表 ──────────────────────────────────────
IFS=',' read -ra DOMAIN_ARRAY <<< "$EXTRA_DOMAINS"
SERVER_NAMES="\"$DEST_DOMAIN\""
for domain in "${DOMAIN_ARRAY[@]}"; do
    domain=$(echo "$domain" | xargs)  # 去掉首尾空格
    [[ -n "$domain" ]] && SERVER_NAMES="$SERVER_NAMES, \"$domain\""
done

# ─── 生成 config.json ──────────────────────────────────────
print_info "正在生成 Xray 配置文件..."
mkdir -p /etc/xray

cat > /etc/xray/config.json <<EOF
{
  "log": {
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "port": $XRAY_PORT,
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "$UUID",
            "flow": "xtls-rprx-vision"
          }
        ],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "dest": "$DEST_DOMAIN:443",
          "serverNames": [
            $SERVER_NAMES
          ],
          "privateKey": "$REALITY_PRIVATE_KEY",
          "shortIds": [
            ""
          ]
        }
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "tag": "direct"
    }
  ]
}
EOF

print_ok "配置文件已生成: /etc/xray/config.json"

# ─── 安装 Docker（如果需要） ──────────────────────────────
if [[ "$INSTALL_DOCKER" == true ]]; then
    print_info "正在安装 Docker..."
    # 检查系统包管理器
    if command -v apt &>/dev/null; then
        apt update -qq
        apt install -y -qq ca-certificates curl gnupg lsb-release
        install -m 0755 -d /etc/apt/keyrings
        curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc 2>/dev/null
        chmod a+r /etc/apt/keyrings/docker.asc
        echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" > /etc/apt/sources.list.d/docker.list
        apt update -qq
        apt install -y -qq docker-ce docker-ce-cli containerd.io
    else
        print_err "不支持的系统（非 apt 系），请手动安装 Docker"
        exit 1
    fi
    systemctl start docker
    systemctl enable docker
    print_ok "Docker 安装完成"
else
    print_ok "Docker 已存在，跳过安装"
fi

# ─── 拉取 Xray 镜像 ──────────────────────────────────────
print_info "正在拉取 Xray Docker 镜像..."
docker pull teddysun/xray
print_ok "Xray 镜像拉取完成"

# ─── 清理旧容器（如果有） ──────────────────────────────────
if docker ps -a --format '{{.Names}}' | grep -q '^xray$'; then
    print_warn "发现已有的 xray 容器，正在删除..."
    docker stop xray &>/dev/null || true
    docker rm xray &>/dev/null || true
fi

# ─── 启动容器 ──────────────────────────────────────────────
print_info "正在启动 Xray 容器..."
docker run -d --name xray --restart unless-stopped \
    -v /etc/xray/config.json:/etc/xray/config.json \
    -p $XRAY_PORT:$XRAY_PORT \
    teddysun/xray

print_ok "Xray 容器启动成功"

# ─── 配置防火墙 ────────────────────────────────────────────
if command -v ufw &>/dev/null; then
    print_info "正在配置防火墙..."
    ufw allow $XRAY_PORT/tcp &>/dev/null || true
    # 如果防火墙未启用，不强制启用（避免 SSH 被锁）
    if ufw status | grep -q "inactive"; then
        print_warn "UFW 防火墙未启用，已放行端口但不会生效"
        print_warn "如需启用请手动运行: ufw enable"
    else
        print_ok "防火墙端口 $XRAY_PORT/tcp 已放行"
    fi
fi

# ─── 启用 BBR ──────────────────────────────────────────────
print_info "正在启用 BBR..."
if ! grep -q "tcp_congestion_control=bbr" /etc/sysctl.conf; then
    echo "net.core.default_qdisc=fq" >> /etc/sysctl.conf
    echo "net.ipv4.tcp_congestion_control=bbr" >> /etc/sysctl.conf
    sysctl -p &>/dev/null
    print_ok "BBR 已启用"
else
    print_ok "BBR 已启用（跳过）"
fi

# ─── 输出结果 ──────────────────────────────────────────────
clear
echo ""
echo "======================================================"
echo -e "  ${GREEN}✅ Xray VLESS+Reality 安装完成！${NC}"
echo "======================================================"
echo ""
echo -e "${YELLOW}服务器配置信息（请妥善保存）：${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "  ${BLUE}地址 (Address):${NC}     $(curl -s ifconfig.me 2>/dev/null || echo '请自行查看本机 IP')"
echo -e "  ${BLUE}端口 (Port):${NC}         $XRAY_PORT"
echo -e "  ${BLUE}用户 ID (UUID):${NC}      $UUID"
echo -e "  ${BLUE}流控 (Flow):${NC}         xtls-rprx-vision"
echo -e "  ${BLUE}传输 (Network):${NC}      tcp"
echo -e "  ${BLUE}伪装 (Header):${NC}       none"
echo -e "  ${BLUE}安全 (Security):${NC}     reality"
echo -e "  ${BLUE}SNI:${NC}                 $DEST_DOMAIN"
echo -e "  ${BLUE}Fingerprint:${NC}         chrome"
echo -e "  ${BLUE}公钥 (PublicKey):${NC}    $REALITY_PUBLIC_KEY"
echo -e "  ${BLUE}ShortId:${NC}             （留空）"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo -e "${YELLOW}客户端配置（v2rayN / v2rayNG）：${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Address:    $(curl -s ifconfig.me 2>/dev/null || echo '<本机公网 IP>')"
echo "  Port:       $XRAY_PORT"
echo "  UUID:       $UUID"
echo "  Flow:       xtls-rprx-vision"
echo "  Network:    tcp"
echo "  Security:   reality"
echo "  SNI:        $DEST_DOMAIN"
echo "  Fingerprint: chrome"
echo "  PublicKey:  $REALITY_PUBLIC_KEY"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo -e "${YELLOW}管理命令：${NC}"
echo "  docker ps                      # 查看容器状态"
echo "  docker logs xray --tail 20     # 查看日志"
echo "  docker restart xray            # 重启"
echo "  cat /etc/xray/config.json      # 查看配置"
echo ""
echo -e "${GREEN}安装完成，祝使用愉快！${NC}"
echo ""
