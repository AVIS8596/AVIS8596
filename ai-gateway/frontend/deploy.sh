#!/usr/bin/env bash
# 构建并部署前端。用法：cd frontend && ./deploy.sh
set -euo pipefail
cd "$(dirname "$0")"
[ -f .env ] || cp .env.example .env
docker compose build
docker compose up -d
port=$(grep -E '^FRONTEND_PORT=' .env | cut -d= -f2); port=${port:-80}
for i in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:${port}/api/status" >/dev/null 2>&1; then
    echo "前端已启动并连通后端: http://<服务器IP>:${port}"
    exit 0
  fi
  sleep 2
done
echo "前端已启动，但 /api/status 不通，请检查 BACKEND_UPSTREAM 和后端状态：docker compose logs web" >&2
exit 1
