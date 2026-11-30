#!/bin/bash
# App tier: a minimal API on port 8080. Runs at every boot.
# Terraform template: secret_id, db_host, db_name, db_user and env are filled in by templatefile().
# No secrets here: only the secret's NAME; the password is read from Secret Manager at runtime, as dev-app-sa.
set -euo pipefail

if ! python3 -c "import psycopg2" 2> /dev/null; then
  apt-get update -q
  apt-get install -y -q python3-psycopg2 # Postgres driver, downloaded through Cloud NAT
fi

mkdir -p /opt/app
cat > /opt/app/server.py <<'EOF'
import base64
import json
import socket
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer

import psycopg2

SECRET_ID = "${secret_id}"
DB_HOST = "${db_host}"
DB_NAME = "${db_name}"
DB_USER = "${db_user}"
ENV = "${env}"

METADATA_TOKEN_URL = "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token"
_password = None  # kept in memory only, never written to disk or returned


def zone():
    # e.g. projects/123/zones/us-central1-b -> us-central1-b (shown on the demo page)
    try:
        req = urllib.request.Request("http://metadata.google.internal/computeMetadata/v1/instance/zone", headers={"Metadata-Flavor": "Google"})
        with urllib.request.urlopen(req, timeout=2) as resp:
            return resp.read().decode().rsplit("/", 1)[-1]
    except Exception:
        return "unknown"


ZONE = zone()


def get_json(url, headers):
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=5) as resp:
        return json.load(resp)


def db_password():
    # The VM's identity (dev-app-sa) gets a short-lived token from the metadata server: no key file on disk
    global _password
    if _password is None:
        token = get_json(METADATA_TOKEN_URL, {"Metadata-Flavor": "Google"})["access_token"]
        url = "https://secretmanager.googleapis.com/v1/" + SECRET_ID + "/versions/latest:access"
        payload = get_json(url, {"Authorization": "Bearer " + token})["payload"]["data"]
        _password = base64.b64decode(payload).decode()
    return _password


def db_status():
    try:
        conn = psycopg2.connect(
            host=DB_HOST, dbname=DB_NAME, user=DB_USER, password=db_password(),
            sslmode="require", connect_timeout=5,
        )
        with conn, conn.cursor() as cur:
            cur.execute("SELECT version(), (SELECT ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid())")
            version, ssl = cur.fetchone()
        conn.close()
        return 200, {"database": "connected", "host": DB_HOST, "ssl": ssl, "version": version.split(" on ")[0]}
    except Exception as exc:  # report the failure type, never the password
        return 503, {"database": "error", "host": DB_HOST, "error": type(exc).__name__}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        status = 200
        if self.path == "/health":
            body = {"status": "ok"}
        elif self.path == "/db":
            status, body = db_status()
        else:
            body = {"tier": "app", "env": ENV, "host": socket.gethostname(), "zone": ZONE}
        data = json.dumps(body).encode()
        self.send_response(status)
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
systemctl enable app
systemctl restart app
