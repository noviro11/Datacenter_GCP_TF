#!/bin/bash
# Web tier: nginx on port 80, forwards /api/ to the app tier through the internal load balancer.
# Runs at every boot (as root, by the Google guest agent).
# Terraform template: app_lb_ip is filled in by templatefile(). No secrets here: VM metadata is readable on the VM.
set -euo pipefail

if ! command -v nginx > /dev/null; then
  apt-get update -q
  apt-get install -y -q nginx # downloaded through Cloud NAT (outbound only)
fi

cat > /var/www/html/index.html <<EOF
<!doctype html>
<title>Web tier</title>
<h1>Web tier is up</h1>
<p>Served by $(hostname)</p>
<p>App tier: <a href="/api/">/api/</a></p>
EOF

# Quoted EOF: nginx variables like $uri stay as they are
cat > /etc/nginx/sites-available/default <<'EOF'
server {
  listen 80 default_server;
  root /var/www/html;
  index index.html;

  location / {
    try_files $uri $uri/ =404;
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
