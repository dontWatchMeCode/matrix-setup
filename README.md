# Matrix + Element Call (Docker Compose with Traefik)

This setup is designed for an external Traefik container:
- No TLS termination in this stack
- Services are attached to external Docker network `proxy`

Services:
- Synapse (Matrix homeserver)
- MatrixRTC backend (LiveKit + lk-jwt-service)
- Element Web
- Element Call (`ghcr.io/element-hq/element-call`)
- Synapse Admin (`awesometechnologies/synapse-admin`)

## 1) Prepare

```bash
./scripts/bootstrap.sh
```

## 2) Start

```bash
docker compose up -d
```

## 3) Firewall (UFW)

Open required firewall ports (default values):

```bash
sudo ufw allow 443/tcp && sudo ufw allow 7881/tcp && sudo ufw allow 50000:50100/udp
```

If you changed `LIVEKIT_TCP_PORT` or `LIVEKIT_UDP_RANGE` in `.env`, use those values instead.

## 4) Create first admin user

```bash
docker compose exec synapse register_new_matrix_user \
  -u admin -p 'change-this-password' -a \
  -c /data/homeserver.yaml http://localhost:8008
```

## Routing model

- `https://$MATRIX_SERVER_NAME` -> Synapse (`/_matrix`, `/_synapse/client`)
- `https://$MATRIX_RTC_HOSTNAME/livekit/jwt` -> lk-jwt-service
- `https://$MATRIX_RTC_HOSTNAME/livekit/sfu` -> LiveKit
- `https://$ELEMENT_WEB_HOSTNAME` -> Element Web
- `https://$ELEMENT_CALL_HOSTNAME` -> Element Call
- `https://$SYNAPSE_ADMIN_HOSTNAME` -> Synapse Admin

## Generated files

- `generated/synapse/homeserver.yaml`
- `generated/livekit/livekit.yaml`
- `generated/element-web/config.json`
- `generated/element-call/config.json`
- `generated/synapse-admin/config.json`

## Important note

This stack expects HTTPS hostnames at the edge proxy and uses those in generated client configs.
