#!/bin/bash
# Web tier: nginx on port 80, forwards /api/ to the app tier through the internal load balancer.
# Runs at every boot (as root, by the Google guest agent).
# Terraform template: app_lb_ip is filled in by templatefile(). No secrets here: VM metadata is readable on the VM.
set -euo pipefail

if ! command -v nginx > /dev/null; then
  apt-get update -q
  apt-get install -y -q nginx # downloaded through Cloud NAT (outbound only)
fi

# Demo page: shows the live path of a request through every tier, and tests Cloud Armor.
# Quoted EOF, then WEB_HOST is replaced: keeps the page free of shell and Terraform interpolation syntax.
cat > /var/www/html/index.html <<'EOF'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>GCP Datacenter</title>
<style>
  body { font-family: -apple-system, Segoe UI, Helvetica, Arial, sans-serif; margin: 0; padding: 32px 16px; background: #f6f7f9; color: #1f2328; }
  main { max-width: 720px; margin: 0 auto; }
  h1 { font-size: 24px; margin: 0 0 4px; }
  p.sub { color: #59636e; margin: 0 0 24px; }
  .hop { background: #fff; border: 1px solid #d1d9e0; border-radius: 8px; padding: 12px 16px; margin: 0 0 8px; display: flex; justify-content: space-between; gap: 12px; }
  .hop b { display: block; }
  .hop span { color: #59636e; font-size: 14px; }
  .ok { color: #1a7f37; font-weight: 600; }
  .bad { color: #cf222e; font-weight: 600; }
  .arrow { text-align: center; color: #8c959f; margin: 0 0 8px; }
  button { margin-top: 16px; padding: 8px 14px; border-radius: 6px; border: 1px solid #d1d9e0; background: #fff; cursor: pointer; font-size: 14px; }
</style>
</head>
<body>
<main>
  <h1>GCP Datacenter (dev)</h1>
  <p class="sub">Live path of this request through the 3 tiers. Refresh to land on another VM when the autoscaler adds some.</p>

  <div class="hop"><div><b>External load balancer + Cloud Armor</b><span>public entry point, port 80</span></div><div class="ok">passed</div></div>
  <div class="arrow">&darr;</div>
  <div class="hop"><div><b>Web VM</b><span>nginx, no public IP</span></div><div class="ok">WEB_HOST</div></div>
  <div class="arrow">&darr; internal load balancer (app.dev.internal)</div>
  <div class="hop"><div><b>App VM</b><span>API, reads the DB password from Secret Manager</span></div><div id="app">checking...</div></div>
  <div class="arrow">&darr; private IP over PSA, SSL required</div>
  <div class="hop"><div><b>Cloud SQL</b><span id="dbinfo">db.dev.internal, encrypted with our KMS key</span></div><div id="db">checking...</div></div>

  <button id="armor">Test Cloud Armor: send an XSS attempt</button>
  <p id="armor-result"></p>
</main>
<script>
  function show(id, text, ok) {
    var el = document.getElementById(id);
    el.textContent = text;
    el.className = ok ? "ok" : "bad";
  }
  fetch("/api/").then(function (r) { return r.json(); })
    .then(function (d) { show("app", d.host, true); })
    .catch(function () { show("app", "unreachable", false); });
  fetch("/api/db").then(function (r) { return r.json(); })
    .then(function (d) {
      if (d.database === "connected") {
        show("db", "connected" + (d.ssl ? " (SSL)" : " (no SSL!)"), d.ssl);
        document.getElementById("dbinfo").textContent = d.host + ", " + d.version;
      } else {
        show("db", "error: " + d.error, false);
      }
    })
    .catch(function () { show("db", "unreachable", false); });
  document.getElementById("armor").onclick = function () {
    fetch("/?q=" + encodeURIComponent("<script>alert(1)</scr" + "ipt>")).then(function (r) {
      var blocked = r.status === 403;
      var el = document.getElementById("armor-result");
      el.textContent = blocked ? "Blocked by Cloud Armor (HTTP 403)" : "Not blocked (HTTP " + r.status + ")";
      el.className = blocked ? "ok" : "bad";
    });
  };
</script>
</body>
</html>
EOF
sed -i "s/WEB_HOST/$(hostname)/" /var/www/html/index.html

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
