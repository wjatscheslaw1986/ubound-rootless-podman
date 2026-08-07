# unbound-rootless-podman

### The secure &amp; safe DNS proxy

### Description

This project features an image for a safely & securely containerized Unbound DNS proxy. The security model is developed around user namespaces and per-service UID ranges.

#### System requirements

- You will need `newuidmap` and `podman` for this project to run.
- The amount to avaiable subordinate UIDs/GIDs in the files `/etc/subuid` and `/etc/subgid` correspondingly, must be sufficient for the requested in the `unbound_run.sh` range.

For example, the `cat /etc/subuid` may return:
```
myuser:100000:67108864
```
Which is sufficient for the 1024 ranges of 65536 identifiers.

#### Quickstart

- Firstly, run the `build.sh` with proper arguments, or without any
- Then, run the `install_autoload.sh` with proper arguments, or without any
- Follow the instructions in the console 
- run `systemctl --user restart podman-unbound.service`

#### Troubleshooting
- Shut down whatever listenes to the ports 53 and 853 on your machine now if anything (you may check it with `ss -tunlp | grep 53`), or modify the ports in the launcher `~/.local/bin/unbound_run.sh` to avoid the conflict.

