#!/usr/bin/env bash
set -euo pipefail

MASTER="${1:-192.168.127.128}"
API_URL="https://${MASTER}:8000"

# Check dependencies
for cmd in curl jq; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "Error: $cmd is required but not installed." >&2
        exit 1
    fi
done

# Login
echo "Authenticating to ${API_URL}..."
login_response=$(curl -sk "${API_URL}/login" \
    -H 'Accept: application/json' \
    -d username=saltapi \
    -d password= \
    -d eauth=pam)

token=$(echo "$login_response" | jq -r '.return[0].token')
if [[ -z "$token" || "$token" == "null" ]]; then
    echo "Error: Failed to obtain auth token." >&2
    echo "$login_response" | jq . 2>/dev/null || echo "$login_response"
    exit 1
fi
echo "Token: ${token}"

# Run command
echo "Fetching CPU info from salt-minion..."
result=$(curl -sk "${API_URL}/" \
    -H 'Accept: application/json' \
    -H "X-Auth-Token: ${token}" \
    -d client=local \
    -d tgt=salt-minion \
    -d fun=status.cpuinfo)

echo "$result" | jq .
