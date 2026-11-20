#!/usr/bin/env bash
# 一键在同一台服务器部署后端 + 前端（Ubuntu/Debian/CentOS）
# 用法：先 ssh 登录服务器，再执行 ./install.sh（非 root 用户用 sudo ./install.sh）
# 不会停止或修改服务器上已有的其他程序（如机器人）；端口被占用时自动换端口。
set -euo pipefail
cd "$(dirname "$0")"

if [ "$(uname -s)" != "Linux" ]; then
  echo "这个脚本要在 Linux 服务器上运行。你现在是在本地电脑（$(uname -s)）上。" >&2
  echo "请先执行 ssh root@服务器IP 登录服务器，看到提示符变成 root@... 后再运行。" >&2
  exit 1
fi
if [ "$(id -u)" -ne 0 ]; then
  echo "请用 root 运行：sudo ./install.sh" >&2
  exit 1
fi

# ---------- 资源检查 ----------
mem_mb=$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo)
swap_mb=$(awk '/SwapTotal/{print int($2/1024)}' /proc/meminfo)
disk_gb=$(df -Pk / | awk 'NR==2{print int($4/1024/1024)}')
echo "服务器资源：内存 ${mem_mb}MB，swap ${swap_mb}MB，剩余磁盘 ${disk_gb}GB"
if [ "$disk_gb" -lt 5 ]; then
  echo "剩余磁盘不足 5GB，镜像和构建放不下，请先清理磁盘。" >&2
  exit 1
fi
# 首次构建前端约需 2GB 内存；不够时临时加 swap（用硬盘补内存），不影响已有程序
if [ $((mem_mb + swap_mb)) -lt 3000 ] && [ ! -e /swapfile ]; then
  echo "内存偏小，创建 2GB swap 文件 /swapfile 供构建使用..."
  fallocate -l 2G /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count=2048 status=none
  chmod 600 /swapfile
  mkswap /swapfile >/dev/null
  swapon /swapfile
  grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# ---------- Docker ----------
if ! command -v docker >/dev/null 2>&1; then
  echo "未检测到 Docker，使用官方脚本安装..."
  curl -fsSL https://get.docker.com | sh
  systemctl enable --now docker
fi
docker compose version >/dev/null 2>&1 || { echo "需要 docker compose v2 插件" >&2; exit 1; }
command -v openssl >/dev/null || { echo "需要 openssl" >&2; exit 1; }

# ---------- 端口：首次安装时避开已被占用的端口 ----------
# 读 /proc/net/tcp{,6} 中处于 LISTEN(0A) 状态的端口，不依赖 ss/netstat
port_busy() {
  local hex; hex=$(printf '%04X' "$1")
  cat /proc/net/tcp /proc/net/tcp6 2>/dev/null | awk -v h="$hex" 'NR>1 && $4=="0A" {split($2,a,":"); if (a[2]==h) f=1} END {exit !f}'
}
free_port() { local p=$1; while port_busy "$p"; do p=$((p + 1)); done; echo "$p"; }

if [ ! -f backend/.env ]; then
  cp backend/.env.example backend/.env && chmod 600 backend/.env
  if port_busy 3000; then
    p=$(free_port 3300)
    sed -i "s|^BACKEND_PORT=.*|BACKEND_PORT=$p|" backend/.env
    echo "3000 端口已被占用，后端改用 127.0.0.1:$p"
  fi
fi
if [ ! -f frontend/.env ]; then
  cp frontend/.env.example frontend/.env
  if port_busy 80; then
    p=$(free_port 8080)
    sed -i "s|^FRONTEND_PORT=.*|FRONTEND_PORT=$p|" frontend/.env
    echo "80 端口已被占用（已有网站/nginx？），前端改用 $p 端口"
  fi
fi

echo "== 1/2 部署后端 =="
./backend/deploy.sh
echo "== 2/2 构建并部署前端（首次构建约 3~15 分钟）=="
./frontend/deploy.sh

port=$(grep -E '^FRONTEND_PORT=' frontend/.env | cut -d= -f2); port=${port:-80}
ip=$(curl -fsS --max-time 5 https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')
suffix=":${port}"; [ "$port" = "80" ] && suffix=""
cat <<MSG

部署完成！
  控制台:       http://${ip}${suffix}   （首次打开按提示创建管理员账号）
  API Base URL: http://${ip}${suffix}/v1
  打不开的话，到云服务商控制台的「安全组/防火墙」放行 TCP ${port} 端口。
MSG
