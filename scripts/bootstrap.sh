#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ROOT_DIR/.env"

if [[ ! -f "$ENV_FILE" ]]; then
	cp "$ROOT_DIR/.env.example" "$ENV_FILE"
	echo "Created $ENV_FILE from .env.example"
fi

replace_if_placeholder() {
	local key="$1"
	local value
	value="$(grep -E "^${key}=" "$ENV_FILE" | sed -E "s/^${key}=//" || true)"
	if [[ "$value" == "__CHANGE_ME__" || -z "$value" ]]; then
		local generated
		generated="$(openssl rand -hex 32)"
		sed -i "s|^${key}=.*|${key}=${generated}|" "$ENV_FILE"
		echo "Generated ${key}"
	fi
}

replace_if_placeholder "POSTGRES_PASSWORD"
replace_if_placeholder "SYNAPSE_REGISTRATION_SHARED_SECRET"
replace_if_placeholder "SYNAPSE_MACAROON_SECRET_KEY"
replace_if_placeholder "SYNAPSE_FORM_SECRET"
replace_if_placeholder "LIVEKIT_SECRET"

append_default_if_missing() {
	local key="$1"
	local value="$2"
	if ! grep -qE "^${key}=" "$ENV_FILE"; then
		printf "\n%s=%s\n" "$key" "$value" >>"$ENV_FILE"
		echo "Added default ${key}"
	fi
}

set_env_value() {
	local key="$1"
	local value="$2"
	local escaped_value
	escaped_value="$(printf '%s' "$value" | sed -e 's/[\\&]/\\\\&/g')"
	sed -i "s|^${key}=.*|${key}=${escaped_value}|" "$ENV_FILE"
}

append_or_set_env_value() {
	local key="$1"
	local value="$2"
	if grep -qE "^${key}=" "$ENV_FILE"; then
		set_env_value "$key" "$value"
	else
		printf "\n%s=%s\n" "$key" "$value" >>"$ENV_FILE"
	fi
}

prepare_file_target() {
	local path="$1"
	mkdir -p "$(dirname "$path")"
	if [[ -d "$path" ]]; then
		if [[ -z "$(ls -A "$path")" ]]; then
			rmdir "$path"
			echo "Removed empty directory at file path: $path"
		else
			echo "ERROR: expected file path but found non-empty directory: $path" >&2
			echo "Please move or remove it, then rerun bootstrap." >&2
			exit 1
		fi
	fi
}

CURRENT_VOLUME_BASE_DIR="$(grep -E '^VOLUME_BASE_DIR=' "$ENV_FILE" | sed -E 's/^VOLUME_BASE_DIR=//' || true)"
DEFAULT_VOLUME_BASE_DIR="."

if [[ -z "$CURRENT_VOLUME_BASE_DIR" ]]; then
	if [[ -t 0 ]]; then
		read -r -p "Volume base directory [${DEFAULT_VOLUME_BASE_DIR}]: " VOLUME_BASE_DIR_INPUT
	else
		VOLUME_BASE_DIR_INPUT=""
	fi

	if [[ -z "$VOLUME_BASE_DIR_INPUT" ]]; then
		VOLUME_BASE_DIR_INPUT="$DEFAULT_VOLUME_BASE_DIR"
	fi
else
	VOLUME_BASE_DIR_INPUT="$CURRENT_VOLUME_BASE_DIR"
fi

append_or_set_env_value "VOLUME_BASE_DIR" "$VOLUME_BASE_DIR_INPUT"
echo "Using VOLUME_BASE_DIR=${VOLUME_BASE_DIR_INPUT}"

MATRIX_HOST="$(grep -E '^MATRIX_SERVER_NAME=' "$ENV_FILE" | sed -E 's/^MATRIX_SERVER_NAME=//' || true)"
RTC_HOST="$(grep -E '^MATRIX_RTC_HOSTNAME=' "$ENV_FILE" | sed -E 's/^MATRIX_RTC_HOSTNAME=//' || true)"

if [[ -n "$MATRIX_HOST" ]]; then
	append_or_set_env_value "MATRIX_BASE_URL" "https://${MATRIX_HOST}"
	append_default_if_missing "SYNAPSE_ADMIN_HOSTNAME" "admin.${MATRIX_HOST}"
fi

if [[ -n "$RTC_HOST" ]]; then
	append_or_set_env_value "MATRIX_RTC_BASE_URL" "https://${RTC_HOST}"
fi

set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

if [[ "$VOLUME_BASE_DIR" == "." ]]; then
	HOST_BASE_DIR="$ROOT_DIR"
elif [[ "$VOLUME_BASE_DIR" = /* ]]; then
	HOST_BASE_DIR="$VOLUME_BASE_DIR"
else
	HOST_BASE_DIR="$ROOT_DIR/$VOLUME_BASE_DIR"
fi

mkdir -p \
	"$HOST_BASE_DIR/generated/synapse" \
	"$HOST_BASE_DIR/generated/livekit" \
	"$HOST_BASE_DIR/generated/element-web" \
	"$HOST_BASE_DIR/generated/synapse-admin" \
	"$HOST_BASE_DIR/generated/element-call" \
	"$HOST_BASE_DIR/synapse_data" \
	"$HOST_BASE_DIR/postgres_data"

prepare_file_target "$HOST_BASE_DIR/generated/synapse/homeserver.yaml"
prepare_file_target "$HOST_BASE_DIR/generated/livekit/livekit.yaml"
prepare_file_target "$HOST_BASE_DIR/generated/element-call/config.json"
prepare_file_target "$HOST_BASE_DIR/generated/element-web/config.json"
prepare_file_target "$HOST_BASE_DIR/generated/synapse-admin/config.json"

cat >"$HOST_BASE_DIR/generated/synapse/homeserver.yaml" <<EOF
server_name: "${MATRIX_SERVER_NAME}"
public_baseurl: "${MATRIX_BASE_URL}/"
pid_file: /data/homeserver.pid

listeners:
  - port: 8008
    tls: false
    type: http
    x_forwarded: true
    resources:
      - names: [client, federation, openid]
        compress: false

database:
  name: psycopg2
  args:
    user: "${POSTGRES_USER}"
    password: "${POSTGRES_PASSWORD}"
    database: "${POSTGRES_DB}"
    host: postgres
    cp_min: 5
    cp_max: 10

redis:
  enabled: true
  host: redis
  port: 6379

media_store_path: /data/media_store
registration_shared_secret: "${SYNAPSE_REGISTRATION_SHARED_SECRET}"
macaroon_secret_key: "${SYNAPSE_MACAROON_SECRET_KEY}"
form_secret: "${SYNAPSE_FORM_SECRET}"
signing_key_path: "/data/${MATRIX_SERVER_NAME}.signing.key"

trusted_key_servers:
  - server_name: "matrix.org"
suppress_key_server_warning: true

experimental_features:
  msc3266_enabled: true
  msc4222_enabled: true
  msc4354_enabled: true

max_event_delay_duration: 24h

rc_message:
  per_second: 0.5
  burst_count: 30

rc_login:
  address:
    per_second: 50
    burst_count: 200
  account:
    per_second: 50
    burst_count: 200
  failed_attempts:
    per_second: 50
    burst_count: 200

rc_registration:
  per_second: 10
  burst_count: 50

rc_invites:
  per_room:
    per_second: 10
    burst_count: 50
  per_user:
    per_second: 10
    burst_count: 50

rc_delayed_event_mgmt:
  per_second: 1
  burst_count: 20

enable_registration: true
registration_requires_token: true
report_stats: false
serve_server_wellknown: true
serve_client_wellknown: true
extra_well_known_client_content:
  "org.matrix.msc4143.rtc_foci":
    - type: livekit
      livekit_service_url: "${MATRIX_RTC_BASE_URL}/livekit/jwt"
EOF

LIVEKIT_UDP_START="${LIVEKIT_UDP_RANGE%-*}"
LIVEKIT_UDP_END="${LIVEKIT_UDP_RANGE#*-}"

cat >"$HOST_BASE_DIR/generated/livekit/livekit.yaml" <<EOF
port: 7880
bind_addresses:
  - "0.0.0.0"
rtc:
  tcp_port: 7881
  port_range_start: ${LIVEKIT_UDP_START}
  port_range_end: ${LIVEKIT_UDP_END}
  use_external_ip: true
keys:
  ${LIVEKIT_KEY}: ${LIVEKIT_SECRET}
room:
  auto_create: false
EOF

cat >"$HOST_BASE_DIR/generated/element-call/config.json" <<EOF
{
  "default_server_config": {
    "m.homeserver": {
      "base_url": "${MATRIX_BASE_URL}",
      "server_name": "${MATRIX_SERVER_NAME}"
    }
  },
  "livekit": {
    "livekit_service_url": "${MATRIX_RTC_BASE_URL}/livekit/jwt"
  },
  "features": {
    "feature_use_device_session_member_events": true
  }
}
EOF

cat >"$HOST_BASE_DIR/generated/element-web/config.json" <<EOF
{
  "default_server_config": {
    "m.homeserver": {
      "base_url": "${MATRIX_BASE_URL}",
      "server_name": "${MATRIX_SERVER_NAME}"
    }
  },
  "disable_custom_urls": true,
  "disable_guests": true,
  "disable_3pid_login": false,
  "brand": "Element",
  "default_country_code": "US",
  "show_labs_settings": false,
  "default_theme": "light",
  "features": {
    "feature_element_call_video_rooms": true,
    "feature_video_rooms": true,
    "feature_group_calls": true,
    "feature_release_announcement": false
  },
  "setting_defaults": {
    "breadcrumbs": true,
    "feature_group_calls": true
  },
  "element_call": {
    "participant_limit": 50,
    "brand": "Element Call"
  }
}
EOF

cat >"$HOST_BASE_DIR/generated/synapse-admin/config.json" <<EOF
{
  "restrictBaseUrl": "${MATRIX_BASE_URL}"
}
EOF

echo "Bootstrap complete. Generated files under $HOST_BASE_DIR and updated .env values."
