---
name: cloudflare-tunnel-coolify
description: Puts a Coolify VPS behind a Cloudflare Tunnel so ports 80/443 can be closed - tunnel, cloudflared as a Coolify service, ingress routes, DNS swap, firewall checklist. Use when the user wants to hide their VPS IP or route a Coolify server through a tunnel.
allowed-tools: Bash, Read, Write, Edit, Glob, AskUserQuestion
---

# Cloudflare Tunnel for Coolify

End state: Browser → Cloudflare edge → cloudflared (a Coolify service) → `https://localhost:443` (the Coolify proxy) or another local service, with 80/443 closed to the internet. Mail server hardening is out of scope.

This skill has no tools of its own. It uses those of the sibling skills, whose SKILL.md files describe them:

- `${CLAUDE_SKILL_DIR}/../coolify/tools`, including `set-config.sh <key> <value>`, which saves to `deploy/.env.deploy`
- `${CLAUDE_SKILL_DIR}/../cloudflare/tools`

`deploy/.env.deploy` must hold `COOLIFY_BASE_URL`, `COOLIFY_API_TOKEN`, `COOLIFY_SERVER_UUID`, `CLOUDFLARE_ZONE_ID`, `CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_API_TOKEN`. The Cloudflare token needs Zone DNS Edit plus account-level Cloudflare Tunnel Write; a DNS-only token is not enough.

## Order

tunnel → cloudflared service → connector healthy → ingress routes → DNS swap → smoke test → firewall

Each step takes live traffic further from the old path, so do not start one until the one before it works.

**Tunnel.** If `CLOUDFLARE_TUNNEL_ID` is already set, ask whether to reuse it. Otherwise run `create-tunnel.sh <name>` (default name `coolify`) and save the id under that key.

**cloudflared service.** If `CLOUDFLARE_TUNNEL_SERVICE_UUID` is set, offer to reuse that service. Otherwise the user picks or names a project, then run `INSTANT_DEPLOY=false create-service.sh <project-uuid> cloudflared cloudflared` and save the uuid under that key. Set the token before the first start:

```bash
source deploy/.env.deploy
api="${COOLIFY_BASE_URL}/api/v1/services/${CLOUDFLARE_TUNNEL_SERVICE_UUID}"
bash <cloudflare-tools>/get-tunnel-token.sh "$CLOUDFLARE_TUNNEL_ID" \
  | jq -R '{data: [{key: "CLOUDFLARE_TUNNEL_TOKEN", value: .}]}' \
  | curl -sS --fail-with-body -o /dev/null -X PATCH "$api/envs/bulk" \
      -H "Authorization: Bearer ${COOLIFY_API_TOKEN}" -H "Content-Type: application/json" -d @-
curl -sS --fail-with-body -X POST "$api/start" -H "Authorization: Bearer ${COOLIFY_API_TOKEN}"
```

- `CLOUDFLARE_TUNNEL_TOKEN` is the Coolify template's variable, which it maps to cloudflared's `TUNNEL_TOKEN`. If the connector does not come up, read the variable name from the service's compose (`GET /api/v1/services/<uuid>`), since templates differ between Coolify versions.
- The template runs with `network_mode: host`; that is why `localhost` in a route means the VPS.
- If Coolify rejects the `cloudflared` type, have the user deploy it once from the dashboard, then read the slug from `GET /api/v1/services`.

Continue only when the tunnel's `status` is `healthy` (`GET https://api.cloudflare.com/client/v4/accounts/<account-id>/cfd_tunnel/<tunnel-id>`).

**Ingress routes.** Build `deploy/tunnel-routes.tsv` from `${CLAUDE_SKILL_DIR}/assets/routes.tsv.example` with the real zone name, or reuse an existing one, and gitignore it.
- Ask which services outside Coolify should be routed (mail admin, monitoring): hostname, host port, http or https, and for https whether the certificate is self-signed and which name it carries. Put them above the wildcard.
- `*.<zone>` does not match the apex. Ask whether to route it; most Coolify users should, because the apex is the A record being replaced. Its row is `<zone>`, `https://localhost:443`, `<zone>`.
- The wildcard reaches Coolify over https on `localhost`, so it needs `originServerName` set to a name the proxy's certificate covers.

Show the user the file, then apply it with `set-tunnel-ingress.sh <tunnel-id> deploy/tunnel-routes.tsv`, which replaces every existing rule.

**DNS swap.** API routes do not create DNS records. Before changing anything, list all records, keep a copy for rollback, and show the user what will change.
- For each non-wildcard hostname in the routes file, delete its A and AAAA records (a record's type cannot change in place, and a leftover AAAA blocks the CNAME), then run `create-record.sh CNAME <full-hostname> <tunnel-id>.cfargotunnel.com true`.
- Coolify subdomains that are CNAMEs to the apex follow it into the tunnel only if the apex was swapped. Those with their own A record, or all of them if the apex stays out, need the same swap.
- Every one of these records must be proxied; a DNS-only CNAME to the tunnel does not work.
- Leave any hostname an MX record points to as a DNS-only A record: the tunnel does not carry public SMTP/IMAP. Give a mail admin UI a hostname of its own.

**Smoke test.** Check over HTTPS the apex (if routed), each hostname in the routes file, and one Coolify app, then have the user confirm in a private browser window. Do not go on to the firewall without that confirmation.
- 502: `originServerName` is missing or wrong
- 526: origin certificate mismatch
- Wrong app loads: route order
- Otherwise read cloudflared's logs: `GET /api/v1/services/<uuid>/logs?sub_service_name=cloudflared` (`get-app-logs.sh` covers applications only)

**Firewall.** The user does this step, over Tailscale SSH, so that a mistake does not lock them out. Give them the target state:

| Port | State |
|---|---|
| 80, 443/tcp | closed |
| 22/tcp | Tailscale only |
| 41641/udp (Tailscale) | open |
| 25, 465, 587, 993/tcp (mail) | open if this host serves mail |
| 4190/tcp (Sieve) | open if used |

`sudo ufw deny 80/tcp` and `443/tcp` are not enough: Docker publishes the Coolify proxy's ports with its own iptables rules, which bypass ufw. Close them in the hosting provider's firewall, or with `ufw-docker` if there is none. The same applies to Coolify's direct ports 8000, 6001 and 6002 once the dashboard works on its domain. The check is from a machine outside the VPS and its tailnet: `curl -k --connect-timeout 5 https://<vps-public-ip>` must fail while the sites still load. If something breaks, reopen 80/443 to isolate the cause.

## Adding an app later

- Coolify app: set its domain to `<sub>.<zone>` and add a proxied CNAME from it to the apex, or to `<tunnel-id>.cfargotunnel.com` if the apex is not routed. The wildcard route already covers it.
- Anything else: add a row above the wildcard, re-run `set-tunnel-ingress.sh`, add the proxied CNAME.
