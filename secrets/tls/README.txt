Place production TLS certs here before starting the stack:
- /home/me/temp/test/matrix-compose/new-setup/current/secrets/tls/fullchain.pem
- /home/me/temp/test/matrix-compose/new-setup/current/secrets/tls/privkey.pem

If you're using an external reverse proxy/LB for TLS termination,
remove the reverse-proxy service TLS responsibilities and proxy to internal services instead.
