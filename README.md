# Matrix + Element Call (Docker Compose with Traefik)

This setup is designed for an external Traefik container:
- No TLS termination in this stack
- Single proxy port (`PROXY_PORT`, default `3001`)
- Services are attached to external Docker network `proxy`

Services:
- Synapse (Matrix homeserver)
- MatrixRTC backend (LiveKit + lk-jwt-service)
- Element Web
- Element Call (`ghcr.io/element-hq/element-call`)

## 1) Prepare

1. Create/edit env:
   ```bash
   cd current
   cp .env.example .env
   ```
2. Set hostnames and proxy settings in `.env`:
   - `MATRIX_SERVER_NAME`
   - `MATRIX_RTC_HOSTNAME`
   - `ELEMENT_WEB_HOSTNAME`
   - `ELEMENT_CALL_HOSTNAME`
   - `PROXY_SCHEME`
   - `PROXY_PORT`
3. Ensure the external Docker network exists:
   ```bash
   docker network create proxy
   ```
4. Run bootstrap:
   ```bash
   ./scripts/bootstrap.sh
   ```

## 2) Start

```bash
docker compose up -d
```

## 3) Create first admin user

```bash
docker compose exec synapse register_new_matrix_user \
  -u admin -p 'change-this-password' -a \
  -c /data/homeserver.yaml http://localhost:8008
```

## Routing model

- `http://$MATRIX_SERVER_NAME:$PROXY_PORT` -> Synapse (`/_matrix`, `/_synapse/client`)
- `http://$MATRIX_RTC_HOSTNAME:$PROXY_PORT/livekit/jwt` -> lk-jwt-service
- `http://$MATRIX_RTC_HOSTNAME:$PROXY_PORT/livekit/sfu` -> LiveKit
- `http://$ELEMENT_WEB_HOSTNAME:$PROXY_PORT` -> Element Web
- `http://$ELEMENT_CALL_HOSTNAME:$PROXY_PORT` -> Element Call

## Generated files

- `generated/synapse/homeserver.yaml`
- `generated/livekit/livekit.yaml`
- `generated/element-web/config.json`
- `generated/element-call/config.json`

## Important note

This is HTTP-only internal proxy mode. For internet-facing deployments, put TLS in front (or re-enable TLS termination in-proxy).
