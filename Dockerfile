# syntax=docker/dockerfile:1
FROM rust:1.100-trixie@sha256:e84068000361bf3d4a5ba2b7647f62893528b1eb9f847d7a23b493f5ce8ea254 AS build
WORKDIR /src
COPY Cargo.toml Cargo.lock ./
COPY src ./src
RUN cargo build --release --locked && cp target/release/lore-gateway /lore-gateway

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
RUN install -d -m 0700 -o 10001 -g 10001 /data
COPY --from=build /lore-gateway /usr/local/bin/lore-gateway
USER 10001:10001
ENV GATEWAY_BIND=0.0.0.0:8080 GATEWAY_DB=/data/gateway.sqlite
VOLUME /data
EXPOSE 8080
ENTRYPOINT ["lore-gateway"]
