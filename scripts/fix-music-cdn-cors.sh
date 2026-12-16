#!/bin/bash
# Safe Nginx snippet for coach music CORS on dl.gymaipro.ir (include inside your server {} block).
# Run ON dl server as root, then add: include /etc/nginx/snippets/dl-gymaipro-cors.conf; inside server { ... }.
set -euo pipefail

mkdir -p /etc/nginx/snippets
SNIPPET="/etc/nginx/snippets/dl-gymaipro-cors.conf"

cat > "$SNIPPET" <<'EOF'
# GymAI Pro — allow browser audio fetch/stream strictly from official origins
location ~* ^/coaches_music/.*\.(mp3|m4a|ogg|wav)$ {
    set $cors_origin "";
    if ($http_origin ~* '^https://(app\.)?gymaipro\.ir$') {
        set $cors_origin $http_origin;
    }

    if ($request_method = OPTIONS) {
        add_header Access-Control-Allow-Origin $cors_origin always;
        add_header Vary Origin always;
        add_header Access-Control-Allow-Methods "GET, HEAD, OPTIONS" always;
        add_header Access-Control-Allow-Headers "Range, Content-Type, Authorization" always;
        add_header Access-Control-Max-Age 86400 always;
        return 204;
    }

    add_header Access-Control-Allow-Origin $cors_origin always;
    add_header Vary Origin always;
    add_header Access-Control-Allow-Methods "GET, HEAD, OPTIONS" always;
    add_header Access-Control-Expose-Headers "Content-Length, Content-Range, Accept-Ranges" always;
}
EOF

echo "Snippet written to $SNIPPET"
echo "Include it inside your dl.gymaipro.ir server {} block, then run: nginx -t && systemctl reload nginx"
