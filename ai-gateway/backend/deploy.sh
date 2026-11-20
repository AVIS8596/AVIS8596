#!/usr/bin/env bash
# 部署/更新后端。用法：cd backend && ./deploy.sh
set -euo pipefail
cd "$(dirname "$0")"

[ -f .env ] || { cp .env.example .env; chmod 600 .env; }
# 仍是占位值的密码自动替换为随机值（已有的不会改动）
for k in POSTGRES_PASSWORD REDIS_PASSWORD SESSION_SECRET; do
  if grep -q "^$k=change-me$" .env; then
    sed -i "s|^$k=.*|$k=$(openssl rand -hex 24)|" .env
    echo "已为 $k 生成随机值（保存在 backend/.env，请妥善备份）"
  fi
done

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
