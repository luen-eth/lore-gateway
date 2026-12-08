# Lore Gateway

A Rust relay for independent Lore servers. A Lore administrator enters the HTTPS origin of a gateway and opts in. Participants who also opt into discovery appear in the Lore panel's map with a display alias and two aggregate counts.

## Run a gateway

Build with `cargo build --release --locked`, or build the included Dockerfile. Configure a TLS reverse proxy with a private upstream to the process. Do not expose the plain HTTP port or log request bodies, Authorization headers, or source addresses. Keep the SQLite volume private and persistent.

| Setting | Purpose |
| --- | --- |
| `GATEWAY_ADMIN_TOKEN` | Required 32 random bytes encoded as base64url without padding. Store in the runtime secret configuration. |
| `GATEWAY_BIND` | Internal listener address. Defaults to loopback on port 8080 outside the container. |
| `GATEWAY_DB` | Path to a persistent SQLite database. The container uses its mounted data volume. |

The operator issues a one-time invitation by sending an HTTPS POST to `/v1/invites` with the runtime admin token as a bearer credential. The response contains a `code` that expires in 24 hours. Share it privately with the designated Lore administrator, who enters it alongside the gateway origin in Lore. Health checks can call `/healthz` without credentials.

## Permission flow

1. A participating Lore administrator sends a versioned template or chooses individual operations and a duration in hours.
2. The target Lore inbox displays the request. Its administrator confirms the sender's key fingerprint over a trusted channel, selects explicitly published records, and approves a duration up to the requested limit. Grants start immediately and expire locally. They can be refused or revoked.
3. A Lore server can invoke only those typed operations. The target checks the sender's key, scope, selected records, expiry and revocation for each call. Exports accept a constrained plain-text format. Administrators review exported text for private single-label names.

The relay sees membership, advertised counts, destination identifiers, timing and opaque HPKE envelopes. It has no endpoint for calling arbitrary URLs, relaying TCP or running system commands. TLS authenticates the gateway, per-node credentials authenticate participants to the relay, and authenticated HPKE binds both node keys and routing metadata. A compromised relay can suppress traffic or lie about discovery. The independent fingerprint check prevents a false discovery entry from granting itself access. The network edge can observe originating connections.

Run `cargo test --locked` for the relay and permission checks.
