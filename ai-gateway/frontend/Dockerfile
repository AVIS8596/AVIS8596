# AI 中转站 —— 前端（new-api 管理后台/用户控制台，独立构建为静态站点，由 nginx 提供）
# 源码取自 https://github.com/QuantumNous/new-api 的 web/ 目录（AGPL-3.0），固定到经过检查的版本。
ARG NEW_API_REF=v0.13.2
ARG NEW_API_COMMIT=bee339d279ccecbf8c8a89e14ddbbd902f78bd5d

FROM alpine/git:2.47.2 AS source
ARG NEW_API_REF
ARG NEW_API_COMMIT
WORKDIR /src
RUN git clone --depth 1 --branch "${NEW_API_REF}" https://github.com/QuantumNous/new-api.git . \
 && test "$(git rev-parse HEAD)" = "${NEW_API_COMMIT}" \
 || (echo "源码提交与预期不符，拒绝构建" >&2; exit 1)
# 可选：把自定义的文件放进 frontend/overrides/（保持 web/ 内的相对路径），会覆盖上游源码，用于改 Logo、文案等
COPY overrides/ /src/web/

FROM oven/bun:1.2.23 AS builder
ARG NEW_API_REF
WORKDIR /build
COPY --from=source /src/web/package.json /src/web/bun.lock ./
RUN bun install --frozen-lockfile
COPY --from=source /src/web/ ./
ENV NODE_OPTIONS=--max-old-space-size=4096
RUN DISABLE_ESLINT_PLUGIN=true VITE_REACT_APP_VERSION=${NEW_API_REF} bun run build

FROM nginx:1.27-alpine
COPY --from=builder /build/dist /usr/share/nginx/html
COPY nginx.conf.template /etc/nginx/templates/default.conf.template
COPY proxy_common.inc /etc/nginx/conf.d/proxy_common.inc
# 只替换我们自己的变量，避免误替换 nginx 的 $uri 等内置变量
ENV NGINX_ENVSUBST_FILTER=^BACKEND_UPSTREAM$ \
    BACKEND_UPSTREAM=http://new-api:3000
EXPOSE 80
