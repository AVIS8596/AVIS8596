proxy_http_version 1.1;
proxy_set_header Host $host;
proxy_set_header X-Real-IP $remote_addr;
proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
proxy_set_header X-Forwarded-Proto $scheme;
proxy_set_header Upgrade $http_upgrade;          # Realtime / WebSocket
proxy_set_header Connection $connection_upgrade;
# 流式输出（SSE）必须关闭缓冲，否则会一次性吐出
proxy_buffering off;
proxy_cache off;
proxy_request_buffering off;
chunked_transfer_encoding on;
# 长思考/长输出模型
proxy_connect_timeout 60s;
proxy_send_timeout 600s;
proxy_read_timeout 600s;
