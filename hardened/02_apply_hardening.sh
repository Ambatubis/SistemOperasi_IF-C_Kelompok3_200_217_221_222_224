#!/usr/bin/env bash
set -euo pipefail
if [[ $EUID -ne 0 ]]; then echo "Jalankan: sudo $0"; exit 1; fi

if [[ ! -s /home/testuser/.ssh/authorized_keys ]]; then
  echo "STOP: /home/testuser/.ssh/authorized_keys belum ada. Pasang dan uji SSH public key dari Attacker terlebih dahulu."
  exit 1
fi

# Simpan konfigurasi asli untuk pemulihan.
cp -a /etc/ssh/sshd_config "/etc/ssh/sshd_config.backup.$(date +%Y%m%d%H%M%S)"
mkdir -p /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/00-lab-hardening.conf <<'SSHCONF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
MaxAuthTries 3
LoginGraceTime 20
AllowUsers testuser
ClientAliveInterval 300
ClientAliveCountMax 0
SSHCONF

# Pastikan permission key benar.
chown -R testuser:testuser /home/testuser/.ssh
chmod 0700 /home/testuser/.ssh
chmod 0600 /home/testuser/.ssh/authorized_keys

sshd -t
systemctl restart ssh
systemctl enable --now fail2ban

# Konfigurasi jail lokal; backend systemd mendeteksi log sshd dari journal.
cat > /etc/fail2ban/jail.d/sshd-lab.local <<'F2B'
[sshd]
enabled = true
port = ssh
filter = sshd
backend = systemd
maxretry = 3
findtime = 120
bantime = 600
F2B
systemctl restart fail2ban

# Firewall: izinkan SSH sebelum mengaktifkan UFW agar akses admin tidak terputus.
ufw allow OpenSSH
ufw default deny incoming
ufw default allow outgoing
ufw --force enable

# Aktifkan auditd dan syslog forwarder jika sudah dikonfigurasi pada tahap base.
systemctl enable --now auditd rsyslog
rsyslogd -N1
systemctl restart rsyslog

echo "Hardening diterapkan. Verifikasi dari console/server:"
echo "  sshd -t"
echo "  systemctl status ssh fail2ban"
echo "  fail2ban-client status sshd"
echo "  ufw status verbose"
echo "PENTING: jangan tutup sesi SSH lama sebelum menguji login key dari terminal baru."
echo "PasswordAuthentication no berarti Hydra password tidak dapat menguji password dan Fail2ban mungkin tidak melihat Failed password."
