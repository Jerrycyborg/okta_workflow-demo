#!/bin/bash
# test_offboarding.sh
# Simulates the HRIS termination webhook payload that triggers the offboarding Okta Workflow.
# WARNING: If pointed at a real Okta Workflow connected to real systems, this WILL deactivate accounts.
# Always test against a sandbox Okta org first.

WEBHOOK_URL="${OKTA_OFFBOARDING_WEBHOOK_URL:-https://hooks.workflows.okta.com/api/flo/YOUR_OFFBOARDING_FLOW_ID/invoke}"
API_KEY="${OKTA_WORKFLOW_API_KEY:-YOUR_CLIENT_TOKEN}"

PAYLOAD=$(cat <<EOF
{
  "work_email":       "test.leaver@techcorp.io",
  "okta_user_id":    "00u_TEST_USER_ID_REPLACE_ME",
  "last_day":        "$(date +%Y-%m-%d)",
  "manager_email":   "cto@techcorp.io",
  "department":      "Engineering",
  "device_serial":   "C02XY1234ABC",
  "intune_device_id":"INTUNE_DEVICE_ID_REPLACE_ME",
  "data_transfer_to":"cto@techcorp.io"
}
EOF
)

echo "--- Sending offboarding webhook payload ---"
echo "$PAYLOAD" | python3 -m json.tool
echo ""
echo "⚠️  WARNING: This will trigger real deactivation if connected to production. Continue? (y/N)"
read -r confirm
if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
  echo "Aborted."
  exit 0
fi

echo "--- Posting to: $WEBHOOK_URL ---"
curl -s -X POST "$WEBHOOK_URL" \
  -H "Content-Type: application/json" \
  -H "x-api-client-token: $API_KEY" \
  -d "$PAYLOAD" | python3 -m json.tool

echo ""
echo "--- Done. Check Okta Workflows execution history and Jira IT queue. ---"
