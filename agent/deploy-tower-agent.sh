#!/bin/bash
# Deploy the Wazuh host-monitoring agent container on an Unraid tower.
# It registers under the tower's own hostname and reports to the manager (Tower01).
# Run on the tower:  curl -fsSL <raw-url>/agent/deploy-tower-agent.sh | bash
set -euo pipefail
DIR=/mnt/user/appdata/wazuh-agent
base=https://raw.githubusercontent.com/jbowensii/wazuh-template/main/agent
mkdir -p "$DIR"
cd "$DIR"
curl -fsSL "$base/docker-compose.yml" -o docker-compose.yml
curl -fsSL "$base/ossec.conf" -o ossec.conf
docker compose up -d
sleep 10
echo "--- container: $(docker ps --filter name=wazuh-agent --format '{{.Names}} {{.Status}}')"
echo "--- agent log:"
docker exec wazuh-agent sh -c 'grep -iE "Requesting a key|Valid key|Connected to the server|ERROR|Unable" /var/ossec/logs/ossec.log | tail -n 8' 2>/dev/null || true
