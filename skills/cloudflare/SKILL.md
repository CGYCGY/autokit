---
name: cloudflare
description: Manages Cloudflare DNS records and Zero Trust tunnels (cloudflared) through the API. Use when the user wants to change or inspect DNS, or create a tunnel or its ingress routes, on Cloudflare.
allowed-tools: Bash, Read, Write
---

# Cloudflare

Tools are in `${CLAUDE_SKILL_DIR}/tools`. Run them from the project root: they read `deploy/.env.deploy` there.

- `CLOUDFLARE_API_TOKEN`: DNS edit on the zone; the tunnel tools also need `Cloudflare Tunnel Write` on the account
- `CLOUDFLARE_ZONE_ID`: every DNS tool except `find-zone-id.sh`, which looks it up
- `CLOUDFLARE_ACCOUNT_ID`: tunnel tools

## DNS

| Tool | Args | Output |
|------|------|--------|
| `find-zone-id.sh` | `<domain>` | zone id |
| `get-zone-name.sh` | none | zone name, e.g. `example.com` |
| `list-records.sh` | `[type] [name]` | `id\|type\|name\|content\|proxied` per line, all pages |
| `create-record.sh` | `<type> <name> <content> [proxied\|priority]` | record id; A, AAAA, CNAME, MX, TXT, SRV, CAA |
| `delete-record.sh` | `<record-id>` | deleted record id |

- The `list-records.sh` name filter is an exact match on the full name: `app.example.com`, or `example.com` for the apex. `create-record.sh` also takes `app` or `@` and completes it, but only if the token can read the zone; otherwise it warns and uses the name as given, so prefer full names.
- `create-record.sh` updates an existing A, AAAA or CNAME of that name, and stops with a list if there are several. For TXT, MX, SRV and CAA it updates only a record with the same value and otherwise adds one, so to change a value (an SPF record, say) also delete the old record: two SPF records are invalid.
- The fourth argument is `proxied` for A/AAAA/CNAME (default `true`; mail hosts need `false`) and priority for MX (default 10) and SRV (default 0). SRV content is `"weight port target"`; CAA content is `"flags tag value"`.

## Tunnels

| Tool | Args | Output |
|------|------|--------|
| `create-tunnel.sh` | `<tunnel-name>` | tunnel id; remotely managed (`config_src: cloudflare`) |
| `get-tunnel-token.sh` | `<tunnel-id>` | connector token, a secret; cloudflared reads it from `TUNNEL_TOKEN` |
| `set-tunnel-ingress.sh` | `<tunnel-id> <routes-file>` | `ok`; replaces all ingress rules |

The routes file is TSV: `hostname`, `service`, then optional `originServerName` and `noTLSVerify` (`true`). Cloudflare matches top to bottom, so wildcards go last; an `http_status:404` catch-all is appended automatically. To set only `noTLSVerify`, leave the `originServerName` column empty but keep its tab.

Routes set through the API do not create DNS records; only the dashboard does that. For each routed hostname also run `create-record.sh CNAME <hostname> <tunnel-id>.cfargotunnel.com true`.
