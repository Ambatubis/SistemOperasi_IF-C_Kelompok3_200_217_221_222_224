#!/usr/bin/env bash
set -euo pipefail
if [[ $EUID -ne 0 ]]; then echo "Jalankan: sudo $0"; exit 1; fi

read -r -p "IP SIEM (kosongkan jika belum menyiapkan forwarding): " SIEM_IP
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y openssh-server lynis fail2ban ufw rsyslog auditd
hostnamectl set-hostname target-hardened
systemctl enable --now ssh auditd

if ! id testuser >/dev/null 2>&1; then
  adduser testuser
else
  echo "User testuser sudah ada; tidak dibuat ulang."
fi

# Tahap awal masih mengizinkan password agar ssh-copy-id dapat dilakukan.
mkdir -p /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/00-lab-bootstrap.conf <<'SSHCONF'
PasswordAuthentication yes
PubkeyAuthentication yes
PermitRootLogin no
SSHCONF
sshd -t
systemctl restart ssh

if [[ -n "$SIEM_IP" ]]; then
  cat > /etc/rsyslog.d/90-lab-forward.conf <<EOF2
auth,authpriv.* @${SIEM_IP}:514
EOF2
  rsyslogd -N1
  systemctl restart rsyslog
fi

echo "Base hardened target siap. IP:"
ip -4 -brief address
echo "SEBELUM menjalankan 02_apply_hardening.sh, dari Kali lakukan ssh-keygen, ssh-copy-id, lalu tes ssh key."
