# unbound-rootless-podman

A rootless Podman deployment of [Unbound](https://nlnetlabs.nl/projects/unbound/) with a security model based on Linux user namespaces and dedicated subordinate UID/GID ranges per service.

## Overview

This project provides a containerized Unbound DNS resolver designed to run with **rootless Podman**.

The container does not require a privileged Podman daemon or a rootful container. Instead, the container's UID/GID namespace is mapped to a dedicated range of subordinate host UIDs/GIDs.

The intended model is to allocate a separate 65,536-ID block to each service. For example:

```text
Service       Container UID range    Host UID range
unbound       0–65535                110000–175535
mysql         0–65535                175536–241071
...
```

This means that an account with UID `9898` inside the Unbound container is represented by a UID from Unbound's dedicated host range (`119898` in this case), rather than sharing the same host UID with UID `9898` in another container.

This provides separation between services at the host user-namespace level in addition to the normal container isolation mechanisms.

## Requirements

The host must provide:

* Linux user namespaces
* [Podman](https://podman.io/)
* `newuidmap` / `newgidmap`
* subordinate UID and GID ranges configured in `/etc/subuid` and `/etc/subgid`
* `systemd --user` if the provided user-service installation is used

Check that subordinate IDs are configured for your user:

```bash
cat /etc/subuid
cat /etc/subgid
```

For example:

```text
myuser:100000:67108864
```

provides 67,108,864 subordinate IDs, which is enough for:

```text
67,108,864 / 65,536 = 1024
```

complete 65,536-ID blocks.

The number of blocks available must be sufficient for the services you intend to run.

## Quick start

### 1. Build the image

Run:

```bash
./build.sh
```

The script can be run without arguments if the default values are suitable.

### 2. Install the service

Run:

```bash
./install_autoload.sh
```

Again, the script can be run without arguments if the defaults are suitable.

The installation script creates the service directory, copies the Unbound configuration, installs the launcher, and creates a `systemd --user` service.

Follow any instructions printed by the installation script.

### 3. Start Unbound

For example:

```bash
systemctl --user restart podman-unbound.service
```

Check the service status with:

```bash
systemctl --user status podman-unbound.service
```

View its logs with:

```bash
journalctl --user -u podman-unbound.service
```

## DNS ports

Unbound normally listens on:

```text
53/tcp
53/udp
853/tcp
853/udp
```

The corresponding host ports must be available.

Before starting the service, check whether something is already using these ports:

```bash
ss -tunlp | grep -E ':(53|853)\b'
```

If another DNS resolver is already listening on port 53, either stop it or temporarily change the host-side ports in:

```text
~/.local/bin/unbound_run.sh
```

For example:

```text
-p 10053:53/udp
-p 10053:53/tcp
```

The first port is the **host** port; the second is the port inside the container.

## Configuration

The Unbound configuration is stored in the service directory under:

```text
~/unbound/etc/
```

The configuration files are mounted into the container and can therefore be changed without rebuilding the image.

The project also keeps Unbound's DNS root data outside the image, including:

* `root.hints` — DNS root-server hints
* `root.key` — DNSSEC trust anchor
* `root.ds` — root DNSSEC delegation information

The writable state required by Unbound is likewise kept outside the container.

## Security model

The container is intended to run with:

* rootless Podman
* a dedicated user namespace
* a dedicated subordinate UID/GID range
* dropped Linux capabilities
* `no-new-privileges`
* a read-only container filesystem
* dedicated writable bind mounts only where required
* temporary filesystems for `/tmp` and runtime directories

The UID/GID namespace is particularly important to this project. A good practice is to use a separate subordinate-ID block for each containerized service. To achieve this, you will likely need to set the second parameter of the `install_autoload.sh` script manually. Choose a distinct UID/GID block index for each of your services.

## Troubleshooting

### Port 53 is already in use

Check:

```bash
ss -tunlp | grep -E ':(53|853)\b'
```

A host DNS resolver such as `systemd-resolved`, `dnsmasq`, or another Unbound instance may already be listening on port 53.

Either stop the conflicting service or change the host-side port mapping in `unbound_run.sh`.

### Check the container UID mapping

You can inspect the UID mapping of a running container with:

```bash
podman exec <container> cat /proc/self/uid_map
```

You can also inspect how Podman presents the container processes on the host:

```bash
podman top <container> huser,user,hpid,pid
```

### Check the Unbound configuration

The image contains `unbound-checkconf`. To validate the configuration:

```bash
podman run --rm \
    -v "$HOME/unbound/etc:/usr/local/etc/unbound:ro" \
    localhost/unbound \
    /usr/local/sbin/unbound-checkconf \
    /usr/local/etc/unbound/unbound.conf
```

## Project status

This project is primarily intended as a personal/reference deployment for running Unbound securely with rootless Podman.

The configuration and scripts are deliberately explicit rather than attempting to hide the Podman and Linux user-namespace configuration behind a general-purpose container entrypoint.

## License

MIT

