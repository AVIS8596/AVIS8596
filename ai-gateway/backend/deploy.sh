#!/usr/bin/env bash
# 部署/更新后端。用法：cd backend && ./deploy.sh
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -f .env ]; then
  cp .env.example .env
  for k in POSTGRES_PASSWORD REDIS_PASSWORD SESSION_SECRET; do
    v=$(openssl rand -hex 24)
    sed -i "s|^$k=.*|$k=$v|" .env
  done
  chmod 600 .env
  echo "已生成 backend/.env（含随机密码，请妥善备份）"
fi

# 拉取失败（如网络问题）时继续使用本地已有镜像
docker compose pull --ignore-pull-failures || true
docker compose up -d
echo "等待后端就绪..."
port=$(grep -E '^BACKEND_PORT=' .env | cut -d= -f2); port=${port:-3000}
for i in $(seq 1 60); do
  if curl -fsS "http://127.0.0.1:${port}/api/status" >/dev/null 2>&1; then
    echo "后端已启动: http://127.0.0.1:${port}"
    exit 0
  fi
  sleep 2
done
echo "后端 120 秒内未就绪，查看日志：docker compose logs --tail=100 new-api" >&2
exit 1
