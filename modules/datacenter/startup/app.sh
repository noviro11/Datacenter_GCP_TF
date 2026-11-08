#!/bin/bash
# App tier: a minimal API on port 8080 (Python, already on the Debian image). Runs at every boot.
# No secrets here: the app will read the DB password from Secret Manager at runtime, as dev-app-sa.
set -euo pipefail

mkdir -p /opt/app
cat > /opt/app/server.py <<'EOF'
import json
import socket
from http.server import BaseHTTPRequestHandler, HTTPServer


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            body = {"status": "ok"}
        else:
            body = {"tier": "app", "host": socket.gethostname()}
        data = json.dumps(body).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
EOF

# Runs as a throwaway unprivileged user (DynamicUser), restarted if it crashes
cat > /etc/systemd/system/app.service <<'EOF'
[Unit]
Description=App tier API
After=network-online.target

[Service]
ExecStart=/usr/bin/python3 /opt/app/server.py
DynamicUser=yes
Restart=always

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now app
