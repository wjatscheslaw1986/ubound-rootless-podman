#!/bin/bash

if [ "$(id -u)" = 0 ]; then
  echo "Please, don't run this script as root"
  exit 1
fi

SERVICE_NAME=${1:-unbound}
SUBUID_BLOCK_INDEX=${2:-0}
BLOCK_SIZE=${3:-65536}
SUBUID_UID_BASE=${4:-100000}

[[ "$SUBUID_BLOCK_INDEX" =~ ^[0-9]+$ ]] ||
{
    echo "SUBUID_BLOCK_INDEX must be a non-negative integer" >&2
    exit 1
}

readonly UNBOUND_USER_UID=9898

INTERMEDIATE_UID_BASE=$((SUBUID_BLOCK_INDEX * BLOCK_SIZE + 1))
HOST_USER_UID=$((SUBUID_UID_BASE + INTERMEDIATE_UID_BASE - 1 + UNBOUND_USER_UID))

mkdir -p "$HOME/$SERVICE_NAME"/{log,dns,etc}

cp ./docker_files/* "$HOME/$SERVICE_NAME"/etc
cp unbound_run.sh $HOME/.local/bin/ && chmod +x $HOME/.local/bin/unbound_run.sh

# Copy DNS root files
if [ -d /usr/share/dns ]; then
  cp /usr/share/dns/* "$HOME/$SERVICE_NAME/dns" 2>/dev/null || echo "Warning: Nothing in /usr/share/dns or copy failed"
else
  echo "Warning: /usr/share/dns does not exist. Try search for root.hints somewhere else."
fi

#curl -o $HOME/$SERVICE_NAME/dns/root.hints https://www.internic.net/domain/named.cache
#echo '#!/bin/bash' > /etc/cron.monthly/curl_root_name_hints.sh
#echo 'wget https://www.internic.net/domain/named.cache -O $HOME/unbound/root/root.hints' >> /etc/cron.monthly/curl_root_name_hints.sh
#chmod +x /etc/cron.monthly/curl_root_name_hints.sh

find $HOME/$SERVICE_NAME/ -type f -exec chmod 644 {} + 
find $HOME/$SERVICE_NAME/ -type d -exec chmod 755 {} + 

#if [ "$(id -u)" != 0 ]; then
	echo "IMPORTANT: run following commands manually:"
	echo "sudo find $HOME/$SERVICE_NAME/ -type f -not -name "root.hints" -exec chown $HOST_USER_UID:$HOST_USER_UID {} +"
	echo "sudo find $HOME/$SERVICE_NAME/ -type d -exec chown $HOST_USER_UID:$HOST_USER_UID {} +"
	echo "sudo chown 0:0 $HOME/$SERVICE_NAME/dns/root.hints"
#else
#	find $HOME/$SERVICE_NAME/ -type f -not -name "root.hints" -exec chown $HOST_USER_UID:$HOST_USER_UID {} + 
#	find $HOME/$SERVICE_NAME/ -type d -exec chown $HOST_USER_UID:$HOST_USER_UID {} +
#	chown 0:0 $HOME/$SERVICE_NAME/dns/root.hints
#fi

servicepath=$HOME/.config/systemd/user/podman-$SERVICE_NAME.service

cat > "$servicepath" << EOF
[Unit]
Description=Podman unbound container service
Before=network.target

[Service]
ExecStart=$HOME/.local/bin/unbound_run.sh $SERVICE_NAME localhost/$SERVICE_NAME $SUBUID_BLOCK_INDEX
#ExecStartPost=/usr/bin/curl -o $HOME/$SERVICE_NAME/root/root.hints https://www.internic.net/domain/named.cache
ExecStop=/usr/bin/podman stop --ignore $SERVICE_NAME
#ExecStopPost=/usr/bin/podman rm --force $SERVICE_NAME
Restart=always
TimeoutStartSec=20
TimeoutStopSec=5

[Install]
WantedBy=default.target
EOF

systemctl --user daemon-reload
systemctl --user enable $servicepath
loginctl enable-linger $(whoami)
