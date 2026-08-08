#!/usr/bin/env bash

set -Eeuo pipefail

# check a user isn't root
if [ "$(id -u)" = 0 ]; then
  echo "Please, don't run this script as root"
  exit 1
fi

SERVICE_NAME=${1:-unbound}
IMAGE=${2:-localhost/unbound}
SUBUID_BLOCK_INDEX=${3:-0}
readonly BLOCK_SIZE=65536

[[ "$SUBUID_BLOCK_INDEX" =~ ^[0-9]+$ ]] ||
{
    echo "SUBUID_BLOCK_INDEX must be a non-negative integer" >&2
    exit 1
}

HOST_UID_BASE=$((SUBUID_BLOCK_INDEX * BLOCK_SIZE))

LAST_UID=$((HOST_UID_BASE + BLOCK_SIZE - 1))

(( LAST_UID <= 512 * BLOCK_SIZE - 1 )) ||
{
    echo "Requested block exceeds allocated subuid range." >&2
    exit 1
}


BASE_DIR="$HOME/$SERVICE_NAME"

UIDMAP=(
	--uidmap=0:$((HOST_UID_BASE + 1)):"${BLOCK_SIZE}"
)

GIDMAP=(
	--gidmap=0:$((HOST_UID_BASE + 1)):"${BLOCK_SIZE}"
)

echo "Variable values:"
echo "HOST_UID_BASE=$HOST_UID_BASE"
echo "LAST_UID=$LAST_UID"
echo "UIDMAP=$UIDMAP"
echo "GIDMAP=$GIDMAP"
echo "BASE_DIR=$BASE_DIR"


podman image exists "$IMAGE" || 
    {
        echo "Image not found: $IMAGE" >&2
        exit 1
    }

# Replace the shell with Podman so signals propagate directly, using 'exec':
exec podman run \
    --rm -it \
    --read-only \
    --cap-drop=ALL \
    --cap-add=NET_BIND_SERVICE \
    --cap-add=SETUID \
    --cap-add=SETGID \
    --security-opt=no-new-privileges \
    --log-driver=journald \
    "${UIDMAP[@]}" \
    "${GIDMAP[@]}" \
    -p 53:53/tcp \
    -p 853:853/tcp \
    -p 53:53/udp \
    -p 853:853/udp \
    --name="$SERVICE_NAME" \
    -v "$BASE_DIR/etc:/usr/local/etc/unbound":rw \
    -v "$BASE_DIR/dns:/opt/unbound/dns":rw \
    -v "$BASE_DIR/log:/opt/unbound/log":rw \
    --tmpfs /tmp:rw,noexec,nosuid,size=64m \
    --tmpfs /run:rw,noexec,nosuid,size=16m \
    --tmpfs /var/run,rw,noexec,nosuid,size=16m \
    "$IMAGE"

