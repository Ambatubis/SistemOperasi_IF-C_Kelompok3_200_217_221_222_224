#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then echo "Jalankan dengan sudo: sudo $0"; exit 1; fi

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y rsyslog ufw

install -d -m 0750 /var/log
cat > /etc/rsyslog.d/10-lab-remote-auth.conf <<'RSYSLOG'
# Terima syslog UDP hanya pada port lab 514.
module(load="imudp")
input(type="imudp" port="514")

# Simpan pesan autentikasi remote ke satu file khusus.
template(name="RemoteAuthLine" type="string" string="%timereported:::date-rfc3339% host=%hostname% source=%fromhost-ip% %syslogtag%%msg%\n")
if ($syslogfacility-text == "auth" or $syslogfacility-text == "authpriv") then {
    action(type="omfile" file="/var/log/remote-auth.log" template="RemoteAuthLine")
    stop
}
RSYSLOG

touch /var/log/remote-auth.log
chmod 0640 /var/log/remote-auth.log
systemctl enable --now rsyslog
rsyslogd -N1
systemctl restart rsyslog

echo "SIEM rsyslog siap menerima UDP/514. IP SIEM:"
ip -4 -brief address

echo "Jika UFW aktif, izinkan hanya subnet lab, contoh: ufw allow from 192.168.56.0/24 to any port 514 proto udp"
echo "Pantau log: tail -f /var/log/remote-auth.log"
