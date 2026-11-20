# AI API 中转站（前后端分离）

基于开源项目 [new-api](https://github.com/QuantumNous/new-api)（v0.13.2，AGPL-3.0，one-api 的增强分支，GitHub 上最常用的 AI 中转系统）搭建：

- **后端** `backend/`：官方镜像 `calciumion/new-api:v0.13.2` + PostgreSQL + Redis，负责 API 转发、渠道管理、令牌、计费、日志。
- **前端** `frontend/`：从 new-api 源码 `web/` 目录（固定到提交 `bee339d`，构建时校验）单独构建成静态站点，由 nginx 提供，并把 API 请求反代到后端。前后端可以部署在同一台或不同服务器上。

```
用户/客户端 ──► 前端 nginx (:80) ──┬─ 页面：/、/console/... 静态文件
                                   └─ /api /v1 /v1beta /mj ... ──► 后端 new-api (:3000) ──► OpenAI / Claude / Gemini / ...
```

## 支持的模型

后台「渠道管理」里可添加：OpenAI（含 Azure）、Anthropic Claude、Google Gemini / Vertex、AWS Bedrock、DeepSeek、通义千问、文心、智谱 GLM、Kimi、豆包/火山、讯飞星火、腾讯混元、MiniMax、xAI Grok、Mistral、Cohere、OpenRouter、SiliconFlow、Ollama、Midjourney、Suno、可灵等，以及任何 **OpenAI 兼容** 接口（选「OpenAI」类型并填自定义 Base URL）。

客户端可用三种格式调用，网关会自动转换到上游格式：

| 格式 | 地址 | 鉴权 |
|---|---|---|
| OpenAI | `http://你的地址/v1/chat/completions`、`/v1/responses`、`/v1/embeddings`、`/v1/images/...` | `Authorization: Bearer sk-xxx` |
| Claude | `http://你的地址/v1/messages` | `x-api-key: sk-xxx` |
| Gemini | `http://你的地址/v1beta/models/{模型}:generateContent` | `?key=sk-xxx` |

## 部署（同一台服务器，最常见）

服务器要求：Linux（Ubuntu 20.04+/Debian 11+/CentOS 8+），1GB 以上内存（运行时约占 400~600MB），5GB 以上剩余磁盘，开放 80 端口。

```bash
git clone -b claude/focused-keller-yb51xr https://github.com/avis8596/avis8596.git
```

```bash
cd avis8596/ai-gateway && sudo ./install.sh
```

脚本会：检查内存/磁盘（内存不足 2GB 时自动加 2GB swap）→ 安装 Docker（若没有）→ 端口 80/3000 被已有程序占用时自动换端口 → 生成随机数据库/Redis/Session 密码到 `backend/.env` → 启动后端 → 构建并启动前端，最后打印访问地址。不会停止或改动服务器上已有的其他程序。

部署后：

1. 浏览器打开 `http://服务器IP`，按提示创建管理员账号。
2. 「渠道管理 → 添加渠道」：选类型、填上游 API Key、选择模型。**新渠道最多约 60 秒后生效**（缓存同步周期）。
3. 「令牌管理 → 添加令牌」：生成 `sk-...`，把它和 Base URL `http://服务器IP/v1` 填进 Cherry Studio、LobeChat、Cursor、Claude Code 等客户端即可。
4. 自己用、不想算钱：「系统设置 → 运营设置」开启**自用模式**。对外售卖：在「分组与模型定价」里设倍率，用「兑换码」或在线充值给用户加额度。未内置价格的自定义模型必须设价格或开自用模式，否则会提示"价格未配置"。

## 分开部署 / 单独更新

```bash
cd backend && ./deploy.sh      # 只部署/更新后端
```

```bash
cd frontend && ./deploy.sh     # 只构建/更新前端
```

**前后端在不同服务器**：

- 后端服务器：`backend/.env` 设 `BACKEND_BIND=0.0.0.0`，云防火墙里 3000 端口只放行前端服务器 IP。
- 前端服务器：`frontend/.env` 设 `BACKEND_UPSTREAM=http://后端IP:3000`、`FRONTEND_EXTERNAL_NET=false`。

**80 端口已被占用（宝塔/已有 nginx）**：`frontend/.env` 里把 `FRONTEND_PORT` 改成 `8080`，再在已有 nginx 上把域名反代到 `127.0.0.1:8080`，并加上 `proxy_buffering off;`（否则流式输出会卡住）。

**自定义前端（Logo、文案、页面）**：把文件按 `web/` 下的相对路径放进 `frontend/overrides/`，重新执行 `frontend/deploy.sh`。大部分文案（首页、公告、关于、页脚、系统名称、Logo 链接）也可以直接在后台「系统设置」里改，无需重新构建。

## HTTPS（有域名时强烈建议）

域名 A 记录指向服务器后，最简单的是在宿主机装 Caddy 自动签证书：把 `FRONTEND_PORT` 改为 `8080` 并重新部署前端，然后

```bash
sudo apt install -y caddy
```

```bash
echo 'api.example.com {
    reverse_proxy 127.0.0.1:8080 {
        flush_interval -1
    }
}' | sudo tee /etc/caddy/Caddyfile && sudo systemctl reload caddy
```

## 国内服务器注意

国内服务器常无法直接访问 Docker Hub / GitHub：

- 给 Docker 配置可用的镜像加速器（`/etc/docker/daemon.json` 的 `registry-mirrors`），或先在海外机器 `docker save` 再 `docker load`。
- 前端构建需要从 GitHub 拉取源码、从 npm 安装依赖；拉不下来可以在本地/海外构建好镜像后 `docker save ai-gateway-web:v0.13.2 | gzip > web.tar.gz` 传到服务器 `docker load`。
- 国内服务器调用 OpenAI/Claude/Gemini 等海外上游通常不通，建议用海外服务器做中转，或在渠道里配置代理。

## 运维

```bash
cd backend && docker compose logs -f --tail=100 new-api   # 后端日志
```

```bash
cd backend && docker compose exec postgres pg_dump -U newapi new-api > backup.sql   # 备份数据库
```

升级：修改 `backend/.env` 的 `NEW_API_VERSION`、`frontend/.env` 的 `NEW_API_REF` 和 `NEW_API_COMMIT`（填该版本 tag 对应的提交哈希），分别执行两个 `deploy.sh`。

## 安全

- `backend/.env` 包含数据库密码和 Session 密钥，已加入 `.gitignore`，不要提交或泄露。
- 后端默认只监听 `127.0.0.1`，外部只能经前端 nginx 访问。
- 上游 API Key 只保存在你自己服务器的数据库里。
- 镜像与源码均来自 new-api 官方仓库/Docker Hub 并固定版本；前端构建会校验源码提交哈希，不一致则拒绝构建。

## 许可证

new-api 采用 AGPL-3.0：若你修改了它的代码并对外提供服务，需要向用户公开修改后的源码。本目录下的部署脚本和配置不受此限制。
