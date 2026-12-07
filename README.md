# Matrix Setup

Docker Compose stack for Synapse, Element Web, and Element Call behind Traefik. LiveKit and its JWT service handle calls. Synapse Admin provides a web admin UI.

## Setup

Requires Docker Compose, Bash, and OpenSSL. Traefik must be on the external Docker network `proxy`. Point the hostnames in `.env` at your HTTPS edge, which must terminate TLS and forward requests to Traefik’s `web` entrypoint.

```sh
[ -f .env ] || cp .env.example .env
# Set the hostnames in .env before running bootstrap.
./scripts/bootstrap.sh
docker compose up -d
```

Bootstrap fills in placeholder secrets and writes service configs under `generated/` in `VOLUME_BASE_DIR`.

Allow TCP 443 at the HTTPS edge. For LiveKit, allow the ports in `.env` (TCP 7881 and UDP 50000–50100 by default). After changing `LIVEKIT_UDP_RANGE`, rerun bootstrap, then apply it with `docker compose up -d`.

## First admin

```sh
docker compose exec synapse register_new_matrix_user -u admin -a \
  -c /data/homeserver.yaml http://localhost:8008
```

Enter a password when prompted, then sign in at the Element Web hostname. See [`docker-compose.yml`](docker-compose.yml) for the Traefik routes.

New users need a registration token to sign up.

## License

MIT, see [LICENSE](LICENSE).
