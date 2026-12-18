#!/usr/bin/env bash
set -euo pipefail
if [[ $EUID -ne 0 ]]; then echo "Jalankan: sudo $0"; exit 1; fi

read -r -p "IP SIEM (kosongkan jika belum menyiapkan forwarding): " SIEM_IP

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y openssh-server lynis rsyslog ufw
hostnamectl set-hostname target-unhardened
systemctl enable --now ssh

if ! id testuser >/dev/null 2>&1; then
  adduser testuser
else
  echo "User testuser sudah ada; tidak dibuat ulang."
fi

# Pastikan password authentication aktif untuk target pembanding.
mkdir -p /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/00-lab-unhardened.conf <<'SSHCONF'
PasswordAuthentication yes
PubkeyAuthentication yes
PermitRootLogin no
SSHCONF
sshd -t
systemctl restart ssh

if [[ -n "$SIEM_IP" ]]; then
  cat > /etc/rsyslog.d/90-lab-forward.conf <<EOF2
# Forward log auth/authpriv ke SIEM lab.
auth,authpriv.* @${SIEM_IP}:514
EOF2
  rsyslogd -N1
  systemctl restart rsyslog
fi

echo "Unhardened target siap. IP:"
ip -4 -brief address
echo "SSH status: systemctl status ssh"
echo "Lynis baseline: sudo lynis audit system | tee ~/lynis-unhardened.txt"
echo "Catatan: jangan gunakan password pribadi; gunakan password lab sementara untuk testuser."
