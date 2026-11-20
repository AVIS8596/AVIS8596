#!/usr/bin/env bash
# 一键在同一台服务器部署后端 + 前端（Ubuntu/Debian/CentOS，需 root 或 sudo）
# 用法：sudo ./install.sh
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v docker >/dev/null 2>&1; then
  echo "未检测到 Docker，使用官方脚本安装..."
  curl -fsSL https://get.docker.com | sh
  systemctl enable --now docker
fi
docker compose version >/dev/null 2>&1 || { echo "需要 docker compose v2 插件" >&2; exit 1; }
command -v openssl >/dev/null || { echo "需要 openssl" >&2; exit 1; }

echo "== 1/2 部署后端 =="
./backend/deploy.sh
echo "== 2/2 构建并部署前端（首次构建约 3~10 分钟，需 2GB+ 内存）=="
./frontend/deploy.sh

port=$(grep -E '^FRONTEND_PORT=' frontend/.env | cut -d= -f2); port=${port:-80}
ip=$(curl -fsS --max-time 5 https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')
cat <<MSG

部署完成！
  控制台:      http://${ip}:${port}   （首次打开按提示创建管理员账号）
  API Base URL: http://${ip}:${port}/v1
MSG
