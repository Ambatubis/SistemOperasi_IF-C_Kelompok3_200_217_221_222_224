#!/usr/bin/env bash
set -euo pipefail
if [[ $EUID -ne 0 ]]; then echo "Jalankan: sudo $0"; exit 1; fi
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y hydra nmap openssh-client
hydra -h >/dev/null
nmap --version | head -n 1
echo "Hydra, Nmap, dan OpenSSH client siap."
