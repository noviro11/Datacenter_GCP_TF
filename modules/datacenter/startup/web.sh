#!/bin/bash
# Web tier: nginx on port 80. Runs at every boot (as root, by the Google guest agent).
# No secrets here: VM metadata (this script) is readable by anyone logged in to the VM.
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
EOF

systemctl enable --now nginx
