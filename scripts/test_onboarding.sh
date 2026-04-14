#!/bin/bash
# test_onboarding.sh
# Simulates the HRIS webhook payload that triggers the onboarding Okta Workflow.
# Use this to test the webhook endpoint during a live demo or local dev setup.
#
# Usage: ./test_onboarding.sh
# Prerequisites: curl, a running ngrok tunnel or Okta Workflows webhook URL

WEBHOOK_URL="${OKTA_WORKFLOW_WEBHOOK_URL:-https://hooks.workflows.okta.com/api/flo/YOUR_FLOW_ID/invoke}"
API_KEY="${OKTA_WORKFLOW_API_KEY:-YOUR_CLIENT_TOKEN}"

PAYLOAD=$(cat <<EOF
{
  "work_email":    "marshal.test.$(date +%s)@techcorp.io",
  "first_name":   "Marshal",
  "last_name":    "Lawrence",
  "department":   "IT",
  "job_title":    "IT Manager",
  "manager_email":"cto@techcorp.io",
  "start_date":   "$(date -v+7d +%Y-%m-%d 2>/dev/null || date -d '+7 days' +%Y-%m-%d)",
  "location":     "Munich",
  "device_serial":"C02XY1234ABC"
}
EOF
)

echo "--- Sending onboarding webhook payload ---"
echo "$PAYLOAD" | python3 -m json.tool
echo ""
echo "--- Posting to: $WEBHOOK_URL ---"

curl -s -X POST "$WEBHOOK_URL" \
  -H "Content-Type: application/json" \
  -H "x-api-client-token: $API_KEY" \
  -d "$PAYLOAD" | python3 -m json.tool

echo ""
echo "--- Done. Check Okta Workflows execution history for results. ---"
