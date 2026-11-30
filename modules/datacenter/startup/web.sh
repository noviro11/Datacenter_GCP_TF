#!/bin/bash
# Web tier: nginx on port 80, forwards /api/ to the app tier through the internal load balancer.
# Runs at every boot (as root, by the Google guest agent).
# Terraform template: app_lb_ip and page (the rendered demo site) are filled in by templatefile(). No secrets here: VM metadata is readable on the VM.
set -euo pipefail

if ! command -v nginx > /dev/null; then
  apt-get update -q
  apt-get install -y -q nginx # downloaded through Cloud NAT (outbound only)
fi

# Demo site (modules/datacenter/startup/index.html, rendered by Terraform for this environment): explains the
# datacenter and shows the live path of a request. Quoted EOF: bash leaves the page untouched.
cat > /var/www/html/index.html <<'EOF'
${page}
EOF

# Which VM and zone answered, for the page's live view (public facts only: name and zone)
ZONE=$(curl -s -H "Metadata-Flavor: Google" http://metadata.google.internal/computeMetadata/v1/instance/zone | awk -F/ '{print $NF}')
printf '{"tier": "web", "host": "%s", "zone": "%s"}\n' "$(hostname)" "$ZONE" > /var/www/html/web.json

# Quoted EOF: nginx variables like $uri stay as they are
cat > /etc/nginx/sites-available/default <<'EOF'
server {
  listen 80 default_server;
  root /var/www/html;
  index index.html;

  # Browsers always re-check the page (cheap, via ETag), so a new deploy shows up without a hard refresh
  location / {
    try_files $uri $uri/ =404;
    add_header Cache-Control "no-cache";
  }

  # Live data for the page: never cached, so every request shows the VM that really answered
  location = /web.json {
    add_header Cache-Control "no-store";
  }

  # web -> internal load balancer -> app VMs (allowed by the firewall rule web-sa -> app-sa:8080)
  location /api/ {
    proxy_pass http://${app_lb_ip}:8080/;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
  }
}
EOF

systemctl enable nginx
systemctl restart nginx
