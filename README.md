# TechCorp — Okta Workflows Onboarding/Offboarding Automation

**Author:** Marshal Lawrence — IT Manager  
**Stack:** Okta Workflows · Google Workspace · Slack · Jira · Intune (MDM) · Cloudflare ZTNA · Snipe-IT · Moodle  
**Target:** < 30 min onboarding · < 15 min offboarding · Zero manual IT intervention for standard hires

---

## What this repo contains

```
okta-workflows-demo/
├── flows/
│   ├── onboarding.flow.json      # Full onboarding flow — 18 steps, HRIS → Day-1 ready
│   └── offboarding.flow.json     # Full offboarding flow — 15 steps, termination → access revoked
├── config/
│   ├── roleMap.json              # Department → Okta groups, Slack channels, Intune profile, Cloudflare group, GWS OU
│   └── connections.example.json  # API connection requirements (no secrets — template only)
├── scripts/
│   ├── test_onboarding.sh        # curl script to simulate HRIS onboarding webhook
│   └── test_offboarding.sh       # curl script to simulate HRIS termination webhook
└── README.md
```

---

## How the flows work

### Onboarding (`onboarding.flow.json`)

Triggered by an HRIS `employee.created` webhook (Personio, BambooHR, etc.).

| Step | Action | Tool |
|------|--------|------|
| 01 | Load department config from roleMap table | Okta Workflows Tables |
| 02 | Create Okta user account | Okta |
| 03 | Assign Okta groups (drives all SCIM provisioning) | Okta |
| 04 | Wait 60s for SCIM to propagate downstream | Okta |
| 05 | Assign Google Workspace licence | GWS Admin SDK |
| 06 | Set Google Workspace Organisational Unit | GWS Admin SDK |
| 07 | Add to Google Groups | GWS Admin SDK |
| 07a | Look up Slack user ID by email | Slack Web API |
| 07b | Resolve Slack channel names to IDs | Slack Web API |
| 08 | Invite to department Slack channels | Slack Web API |
| 09 | Post welcome message to #general | Slack Web API |
| 10 | Create Jira onboarding ticket with checklist | Jira REST API v3 |
| 11 | Log asset in Snipe-IT, assign to user | Snipe-IT REST API |
| 12 | Assign Intune device compliance policy | Microsoft Graph API |
| 12a | Add user to Cloudflare Access group (ZTNA) | Cloudflare API |
| 13 | Enrol user in Moodle security awareness course | Moodle REST API |
| 14a | Delay until start_date (07:00 local time) | Okta |
| 14b | Send Okta activation email | Okta |
| 15 | Write completion record to audit log table | Okta Workflows Tables |

### Offboarding (`offboarding.flow.json`)

Triggered by an HRIS `employee.terminated` webhook.

| Step | Action | Tool |
|------|--------|------|
| 01 | **Deactivate Okta account** (kills all SSO sessions) | Okta ← CRITICAL |
| 02 | Clear all active Okta sessions | Okta |
| 03 | Revoke all OAuth tokens | Okta API |
| 04 | Transfer Google Drive to manager | GWS Data Transfer API |
| 05 | Suspend Google Workspace account | GWS Admin SDK |
| 05a | Look up Slack SCIM user ID by email | Slack SCIM API |
| 06 | Deactivate Slack account | Slack SCIM API |
| 07 | Check in device in Snipe-IT | Snipe-IT REST API |
| 08 | Remote wipe device via Intune | Microsoft Graph API |
| 08a | Revoke Cloudflare Access seat (ZTNA) | Cloudflare API |
| 09 | Remove from all Okta groups | Okta |
| 10 | Create Jira offboarding ticket | Jira REST API v3 |
| 10a | Look up manager Slack user ID | Slack Web API |
| 11 | Notify manager via Slack DM | Slack Web API |
| 12 | Write completion record to audit log table | Okta Workflows Tables |

---

## Setup guide

### 1. Prerequisites

- Okta tenant with Workflows enabled (Okta Workflows is included in Identity Engine)
- Admin access to: Google Workspace, Slack (Business+ or Enterprise Grid), Jira Cloud, Snipe-IT, Microsoft Intune, Cloudflare Zero Trust, Moodle
- An HRIS (Personio / BambooHR) capable of outbound webhooks

### 2. Configure Okta connections

In Okta Workflows, go to **Connections** and create a named connection for each service:

| Connection name | Type | Auth method |
|---|---|---|
| `google_workspace` | Google Workspace | OAuth2 via service account |
| `slack` | Slack | OAuth2 (Bot Token) |
| `jira` | HTTP | Basic Auth (email:api_token, base64) |
| `snipeit` | HTTP | Bearer Token |
| `intune` | HTTP | OAuth2 Client Credentials (Microsoft Graph) |
| `cloudflare` | HTTP | Bearer Token (API Token) |
| `moodle` | HTTP | Query param (wstoken) |

See `config/connections.example.json` for setup instructions per service. **Never commit actual tokens or secrets to this repo.**

### 3. Create the roleMap Table in Okta Workflows

1. In Okta Workflows: open **Tables**
2. Create a new table called `roleMap`
3. Add columns: `department`, `oktaGroups` (list), `slackChannels` (list), `intuneProfileName`, `intuneGroupId`, `cloudflareAccessGroupId`, `googleWorkspaceOU`, `googleGroups` (list), `jiraProjects` (list), `confluenceSpaces` (list), `moodleCohort`, `snipeITCategory`
4. Populate rows from `config/roleMap.json`

Repeat for `onboarding_audit_log` and `offboarding_audit_log` tables (columns evident from the flow JSON).

### 4. Import the flows

Okta Workflows supports importing flows as `.flow` files. The JSON in this repo follows the Okta Workflows internal structure:

1. In Okta Workflows: **Flows** > **Import**
2. Upload `flows/onboarding.flow.json` and `flows/offboarding.flow.json`
3. After import, update all placeholder values (wrapped in `ALL_CAPS` or `YOUR_...`):
   - `JIRA_IT_QUEUE_ACCOUNT_ID` — Atlassian account ID for the IT queue assignee
   - `C_GENERAL_CHANNEL_ID` — Slack channel ID for #general
   - `SECURITY_AWARENESS_COURSE_ID` — Moodle course ID for onboarding security training
   - `INTUNE_GROUP_ID_*` — Entra ID group IDs for Intune device config profile assignment
   - `CF_ACCESS_GROUP_ID_*` — Cloudflare Access group IDs per department
   - `INTUNE_DEVICE_ID_REPLACE_ME` — Intune managed device ID (offboarding test script)
   - `techcorp.atlassian.net` — your Atlassian subdomain
   - `snipeit.techcorp.io` — your Snipe-IT hostname
   - `moodle.techcorp.io` — your Moodle hostname

### 5. Configure HRIS webhook

In Personio / BambooHR:
1. Go to **Settings > Integrations > Webhooks**
2. Add a new webhook for the `employee.created` event
3. Set the URL to your Okta Workflow's **API Endpoint** trigger URL (found in the flow's trigger card)
4. Add the `x-api-client-token` header using the Okta Workflow client token

### 6. Test

```bash
# Set your webhook URL and token
export OKTA_WORKFLOW_WEBHOOK_URL="https://hooks.workflows.okta.com/api/flo/YOUR_FLOW_ID/invoke"
export OKTA_WORKFLOW_API_KEY="YOUR_CLIENT_TOKEN"

# Run the test
chmod +x scripts/test_onboarding.sh
./scripts/test_onboarding.sh
```

Then check:
- Okta Workflows: **Execution History** for the flow run result
- Okta Admin: confirm test user was created
- Google Admin: confirm GWS licence assigned
- Slack: confirm user appears in workspace
- Jira: confirm IT-XXXX ticket created
- Snipe-IT: confirm asset checked out

---

## ISO 27001 audit evidence

This automation produces evidence for the following Annex A controls:

| Control | What the automation produces |
|---|---|
| A.5.15 — Access control | roleMap enforces least-privilege by role from day one |
| A.5.16 — Identity management | Every identity creation is logged in Okta System Log |
| A.5.18 — Access rights removal | Offboarding audit log records timestamp of deactivation |
| A.6.3 — Security awareness | Moodle enrolment auto-triggered; completion tracked per user |
| A.8.5 — Secure authentication | MFA enforced at Okta activation; device policy pushed at enrolment |
| A.8.9 — Configuration management | Intune compliance profile assigned at device setup; CIS benchmark baseline |
| A.8.20 — Network security | Cloudflare ZTNA controls application access by department group |

---

## Security notes

- Treat `connections.example.json` as documentation only — never commit real credentials
- The Sophos remote wipe step (`offboarding step_08`) is irreversible — consider adding a manual approval gate for non-urgent departures
- The Okta service account running these flows should be a dedicated service account with least-privilege API scopes, not a personal admin account
- Rotate all API tokens on a 90-day schedule; log rotation events in your SIEM (Wazuh)
