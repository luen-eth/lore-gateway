# Lore Gateway

> [!IMPORTANT]
> **Development moved to [project-lore](https://github.com/luen-eth/project-lore) on December 17, 2026.**
> [Lore Network](https://github.com/luen-eth/project-lore/commit/824101009acbed2f50f326f485ffc7f032e77e93) now includes the Gateway in the main Lore application.
> Under **Settings → Lore Network**, each administrator can connect to a gateway, host one, do both, or stay standalone.
> Hosting starts disabled. The two roles operate independently.
>
> Follow the [setup and database migration guide](https://github.com/luen-eth/project-lore/blob/main/docs/lore-network.md) before moving an existing relay.
> Use a build containing the linked change. New code, issues and updates belong in [project-lore](https://github.com/luen-eth/project-lore/tree/main/crates/lore-gateway).
> This repository is retained for historical reference. The instructions below describe the legacy standalone service.

## Legacy standalone service

A Rust relay for independent [Lore](https://github.com/luen-eth/project-lore) servers. Each Lore administrator chooses an HTTPS gateway and opts into the connection. Servers that also opt into discovery appear on the Lore panel's map with a display name and aggregate memory and project counts.

## Management interfaces

| Who | Where | What they can do |
| --- | --- | --- |
| Lore server administrator | Their own Lore panel under **Settings → Lore Gateway** | Enter a gateway address and invitation, manage discovery, and review incoming permission requests. |
| Gateway operator | The gateway's HTTPS API | Issue enrollment invitations through `POST /v1/invites` using the gateway admin token. Gateway operator management is API-only in this release. |
| Visitors and health monitors | The gateway's `/` and `/healthz` endpoints | Read the service notice and check health. These endpoints are public. |

### Connect a Lore server

1. Open **Settings → Lore Gateway** in your Lore panel and select **Enable Lore Gateway**. The URL field starts empty.
2. Enter the HTTPS origin supplied by your gateway operator. Use the **One-time invitation** field for the code issued by the gateway operator.
3. Set a display name. Select **List this server on the map** if you want other gateway participants to discover your server, then select **Save connection**.

Use a separate invitation for each server. Each code expires after 24 hours and authorizes one enrollment.

## Run a gateway

Build with `cargo build --release --locked`, or build the included Dockerfile. Configure a TLS reverse proxy with a private upstream to the process. Keep the SQLite volume private and persistent. Exclude credentials, invitation codes, request bodies and source addresses from logs.

| Setting | Purpose |
| --- | --- |
| `GATEWAY_ADMIN_TOKEN` | Required 32 random bytes encoded as base64url without padding. Keep this operator credential in the runtime secret configuration. |
| `GATEWAY_BIND` | Internal listener address. Defaults to loopback on port 8080 outside the container. |
| `GATEWAY_DB` | Path to a persistent SQLite database. The container uses its mounted data volume. |

### Issue a one-time invitation

Load `GATEWAY_ORIGIN` and `GATEWAY_ADMIN_TOKEN` in the operator environment. The following command keeps the token out of the curl arguments.

```sh
: "${GATEWAY_ORIGIN:?Set the gateway HTTPS origin}"
: "${GATEWAY_ADMIN_TOKEN:?Load the operator token from your secret store}"

printf 'header = "Authorization: Bearer %s"\n' "$GATEWAY_ADMIN_TOKEN" |
  curl --proto '=https' --fail --silent --show-error --config - \
    --request POST "${GATEWAY_ORIGIN%/}/v1/invites"
```

Send the returned JSON `code` privately to the Lore administrator. They enter that code into **One-time invitation**. The gateway admin token stays with the operator.

## Security and traffic limits

The gateway API uses bearer credentials and one-time enrollment invitations. The gateway has no built-in reCAPTCHA or Turnstile. Lore's optional reCAPTCHA applies to the Lore admin sign-in on that server.

| Gateway control | Scope and behavior |
| --- | --- |
| Request rate limit | Up to **120 requests per authenticated Lore node per fixed UTC minute**, shared across routes that verify node credentials. The Gateway returns HTTP **429** when the budget is exhausted. |
| Concurrent requests | Tower allows up to **48 in-flight requests per route and method**. |
| Request size | JSON request bodies are limited to **37 KiB**. |
| Capacity limits | Up to **512 unexpired invitations** and **1,000 registered nodes**. Pending relay messages are capped at **32 per sender** and **48 per recipient**. |

The public endpoints, invitation issuance and enrollment are outside the authenticated node's per-minute budget. The gateway has no built-in per-IP request rate limit. For a public deployment, configure and verify machine-compatible limits for these routes at the reverse proxy or WAF. Use a browser challenge only on interactive pages, where the caller can complete it.

The relay sees membership, advertised counts, destination identifiers, timing and opaque HPKE envelopes. Its API carries typed Lore operations. TLS authenticates the gateway, per-node credentials authenticate participants to the relay, and authenticated HPKE binds both node keys and routing metadata. A compromised relay can suppress traffic or misrepresent discovery. The target administrator verifies the sender's fingerprint through an independent channel before granting permission. The network edge can observe originating connections.

## Permission flow

1. A participating Lore administrator sends a versioned template or chooses individual operations and a duration in hours.
2. The target Lore inbox displays the request. Its administrator confirms the sender's key fingerprint over a trusted channel, selects explicitly published records, and approves a duration up to the requested limit. Grants start immediately and expire locally. They can be refused or revoked.
3. A Lore server can invoke only those typed operations. The target checks the sender's key, scope, selected records, expiry and revocation for each call. Exports accept a constrained plain-text format. Administrators review exported text for private single-label names.

Run `cargo test --locked` for the relay and permission checks.

## Typed capability packages

Updated Lore nodes also exchange versioned capability messages over the existing
end-to-end encrypted relay. The relay does not gain credentials or execute work.
Legacy text-export requests remain unchanged; nodes that do not understand a
capability message cannot grant or execute it.

The packages are **Agent Status**, **Integration Read**, **Task**, **Full Access**
and a custom operation selection. The target node keeps a local catalogue of
shareable agents, GitHub repositories, Dokploy services and Cloudflare DNS zones.
Its owner selects exact resources and may narrow the requested operations and
duration. Grants are bound to the verified peer fingerprint, last at most eight
hours, and are checked on receipt, dispatch and response. Removing a resource
revokes affected grants; adding it again never restores old access.

Applications consume `Node::take_capability_calls`, recheck `capability_grant`
while work runs, and return bounded results with `finish_capability_call`. The
queue dispatches each encrypted call at most once, including after a crash;
uncertain writes are never replayed automatically. A task adapter must also
isolate local memory and credentials and recheck consent on every task tool call.
Project Lore provides this adapter. No package grants SSH, vault, wallet or mail
access, and Full Access means only the listed operations on selected resources.
