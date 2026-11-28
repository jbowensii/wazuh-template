#!/bin/bash
# =============================================================================
# Wazuh single-node setup for Unraid
# Run once before first start: bash setup.sh
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# --- Check .env exists ------------------------------------------------------
if [ ! -f .env ]; then
  echo "ERROR: .env not found. Copy .env.example to .env and fill in your passwords first."
  exit 1
fi

# shellcheck source=/dev/null
source .env

# --- Check passwords were changed -------------------------------------------
if echo "$INDEXER_PASSWORD $API_PASSWORD $DASHBOARD_PASSWORD" | grep -q "CHANGE_ME"; then
  echo "ERROR: Default CHANGE_ME passwords detected in .env. Set real passwords first."
  exit 1
fi

# --- Set vm.max_map_count (required by the indexer) -------------------------
CURRENT_MAP_COUNT=$(sysctl -n vm.max_map_count 2>/dev/null || echo "0")
if [ "$CURRENT_MAP_COUNT" -lt 262144 ]; then
  echo "Setting vm.max_map_count=262144 ..."
  sysctl -w vm.max_map_count=262144
  echo "NOTE: This resets on reboot. Add to Unraid's Go script for persistence:"
  echo '  echo "sysctl -w vm.max_map_count=262144" >> /boot/config/go'
fi

# --- Generate TLS certificates ----------------------------------------------
CERT_DIR="$SCRIPT_DIR/config/wazuh_indexer_ssl_certs"
if [ -f "$CERT_DIR/root-ca.pem" ]; then
  echo "Certificates already exist in $CERT_DIR — skipping generation."
  echo "Delete them and re-run if you need fresh certs."
else
  echo "Generating TLS certificates ..."
  docker compose -f generate-certs.yml run --rm generator
  echo "Certificates generated in $CERT_DIR"
fi

# --- Patch wazuh.yml with API password from .env ----------------------------
WAZUH_YML="$SCRIPT_DIR/config/wazuh_dashboard/wazuh.yml"
if [ -f "$WAZUH_YML" ]; then
  # Replace the placeholder password with the real one from .env
  sed -i "s|password: \"MyS3cr37P450r\.\*-\"|password: \"${API_PASSWORD}\"|g" "$WAZUH_YML"
  sed -i "s|username: wazuh-wui|username: ${API_USERNAME}|g" "$WAZUH_YML"
  echo "Patched wazuh.yml with API credentials from .env"
fi

echo ""
echo "=== Setup complete ==="
echo "Start the stack with:  docker compose up -d"
echo "Dashboard will be at:  https://<tower-ip>:${DASHBOARD_PORT}"
echo "Default login:         admin / <your INDEXER_PASSWORD>"
echo ""
