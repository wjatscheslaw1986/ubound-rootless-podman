#!/bin/bash

set -e

if [ "$(id -u)" = 0 ]; then
  echo "Please, don't run this script as root"
  exit 1
fi

podman build --format docker -t $1 .
