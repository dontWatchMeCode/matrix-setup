# Matrix Setup

Docker Compose stack for Synapse, Element Web, and Element Call behind Traefik. LiveKit and its JWT service handle calls. Synapse Admin provides a web admin UI.

## Setup

Requires Docker Compose, Bash, and OpenSSL. Traefik must be on the external Docker network `proxy`. Point the DNS names in `.env` at your HTTPS edge. The stack uses Traefik’s `web` entrypoint and does not terminate TLS.

```sh
cp .env.example .env
# Set the hostnames in .env before running bootstrap.
./scripts/bootstrap.sh
docker compose up -d
```

Bootstrap fills in placeholder secrets and writes service configs under `generated/` in `VOLUME_BASE_DIR`.

Allow TCP 443 at the HTTPS edge. LiveKit also needs TCP 7881 and UDP 50000–50100 by default; use `LIVEKIT_TCP_PORT` and `LIVEKIT_UDP_RANGE` from `.env` if you changed them.

## First admin

```sh
docker compose exec synapse register_new_matrix_user -u admin -a \
  -c /data/homeserver.yaml http://localhost:8008
```

Enter a password when prompted, then sign in at the Element Web hostname. See [`docker-compose.yml`](docker-compose.yml) for the Traefik routes.
