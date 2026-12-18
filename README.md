# LAB SSH HARDENING vs UNHARDENED (4 NODE)

Paket ini adalah **rekonstruksi source code** berdasarkan rancangan tugas pada percakapan, bukan source code asli dari Claude. File yang tersedia pada transkrip tidak memuat seluruh isi kode.

## Topologi
1. `attacker/` — Kali Linux: Hydra dan Nmap.
2. `unhardened/` — Ubuntu Server: SSH password aktif untuk baseline.
3. `hardened/` — Ubuntu Server versi sama: SSH key-only, Fail2ban, UFW, Lynis.
4. `siem/` — Ubuntu Server: rsyslog penerima log auth terpusat.

Jalankan hanya pada perangkat/VM milik kelompok sendiri di jaringan lab yang terisolasi. Jangan jalankan Hydra/Nmap ke jaringan kampus, internet, atau perangkat pihak lain. Ganti seluruh IP contoh dengan IP privat lab yang benar.

## 0. Persiapan jaringan
Semua VM berada pada satu jaringan lab (misalnya VirtualBox Bridged pada router lab yang mengizinkan komunikasi antarklien). Catat IP dengan `ip -4 addr`. Contoh dokumentasi saja:
- Attacker: `192.168.56.10`
- Unhardened: `192.168.56.11`
- Hardened: `192.168.56.12`
- SIEM: `192.168.56.13`

Jangan gunakan IP contoh tanpa memastikan jaringanmu memang memakai subnet itu. Tes `ping` antar node.

## 1. Laptop 4 — SIEM terlebih dahulu
Salin `siem/01_setup_siem.sh` ke Ubuntu SIEM, lalu:
```bash
chmod +x 01_setup_siem.sh
sudo ./01_setup_siem.sh
```
Script menyiapkan rsyslog UDP/514 dan file `/var/log/remote-auth.log`. Buka monitoring:
```bash
sudo tail -f /var/log/remote-auth.log
```
Jika UFW aktif, izinkan UDP 514 hanya dari subnet lab, misalnya:
```bash
sudo ufw allow from 192.168.56.0/24 to any port 514 proto udp
```
Ganti subnet sesuai jaringan lab. Port 514 tidak perlu dibuka ke internet.

## 2. Laptop 2 — Unhardened Target
Salin `unhardened/01_setup_unhardened.sh`, lalu jalankan:
```bash
chmod +x 01_setup_unhardened.sh
sudo ./01_setup_unhardened.sh
```
Script membuat user uji `testuser` dan meminta password saat dijalankan. Gunakan password lab yang sengaja dibuat dan jangan gunakan password akun pribadi. SSH password tetap aktif.

Edit variabel `SIEM_IP` di file script sebelum menjalankan, atau atur forwarding manual dengan petunjuk di script. Lalu jalankan audit:
```bash
sudo lynis audit system | tee ~/lynis-unhardened.txt
```

## 3. Laptop 3 — Hardened Target
Jalankan `hardened/01_setup_hardened_base.sh` seperti langkah di atas. Buat user `testuser` dengan password sementara yang sama seperti target pembanding.

**Penting: pasang dan uji SSH public key sebelum mematikan password authentication.** Dari Kali:
```bash
ssh-keygen -t ed25519 -C "lab-admin"
ssh-copy-id testuser@IP_HARDENED
ssh testuser@IP_HARDENED
```
Pastikan login key berhasil. Jangan tutup sesi admin yang sudah terbuka. Kemudian di target hardened jalankan:
```bash
sudo ./02_apply_hardening.sh
```
Script menambahkan konfigurasi SSH key-only, Fail2ban, UFW, dan rsyslog forwarding. Ganti `SIEM_IP` pada file script terlebih dahulu. Setelah itu tes dari terminal Kali baru:
```bash
ssh testuser@IP_HARDENED
```
Login harus berhasil dengan key. Uji konfigurasi dan status:
```bash
sudo sshd -t
sudo systemctl status ssh fail2ban rsyslog
sudo fail2ban-client status sshd
sudo ufw status verbose
```
Jalankan audit setelah hardening:
```bash
sudo lynis audit system | tee ~/lynis-hardened-after.txt
```

## 4. Laptop 1 — Attacker (Kali)
Salin folder `attacker/` ke Kali. Instal tools:
```bash
chmod +x 01_install_tools.sh
sudo ./01_install_tools.sh
```
Buat wordlist kecil khusus lab:
```bash
chmod +x 02_make_lab_wordlist.sh
./02_make_lab_wordlist.sh
```
Wordlist default berisi `admin123` dan contoh password lab. Pastikan password `testuser` pada target unhardened memang ada di file itu.

Jalankan uji Hydra **hanya terhadap IP target milik kelompok**:
```bash
chmod +x 03_run_hydra_lab.sh
./03_run_hydra_lab.sh
```
Script meminta IP dan memvalidasi bahwa IP termasuk rentang privat IPv4. Gunakan target unhardened dahulu, lalu ulangi dengan IP hardened. Jumlah percobaan dibatasi pada wordlist kecil; jangan memperbesar thread/wordlist untuk jaringan lain.

Scan port lab:
```bash
chmod +x 04_nmap_lab.sh
./04_nmap_lab.sh
```
Masukkan IP privat target yang memang menjadi bagian lab.

## 5. Interpretasi hasil yang benar
- Unhardened: jika password uji ada di wordlist dan SSH password aktif, Hydra dapat menemukan password.
- Hardened: `PasswordAuthentication no` membuat autentikasi password tidak tersedia. Hydra dapat melaporkan metode password tidak didukung / tidak menemukan kredensial. Ini bukan bukti bahwa Fail2ban memblokir IP.
- Karena password auth dimatikan, kegagalan Hydra pada hardened bisa tidak menghasilkan event `Failed password`; akibatnya Fail2ban mungkin tetap `Currently banned: 0`. Catat hasil aktual dan jangan mengklaim IP diblokir jika statusnya tidak menunjukkan demikian.
- Untuk menguji Fail2ban secara terpisah, lakukan percobaan autentikasi gagal yang terkendali pada target lab dengan password authentication sementara aktif, lalu kembalikan ke key-only. Dokumentasikan bahwa ini pengujian terpisah, bukan konfigurasi akhir hardened.
- Bandingkan hasil Lynis aktual. Jangan menyalin skor contoh dari internet atau mengarang angka.

## 6. Bukti yang perlu disimpan
1. `ip a` dan ping antar node.
2. `systemctl status ssh` pada dua target.
3. Lynis sebelum dan sesudah hardening.
4. Output Hydra untuk masing-masing target.
5. `fail2ban-client status sshd` dan `ufw status verbose`.
6. Output Nmap.
7. Log SIEM `/var/log/remote-auth.log` dengan timestamp dan IP sumber.

## 7. Catatan pemulihan
Jika konfigurasi SSH salah, akses lewat console lokal/VirtualBox, lalu:
```bash
sudo rm -f /etc/ssh/sshd_config.d/00-lab-hardening.conf
sudo sshd -t
sudo systemctl restart ssh
```
Jangan menutup sesi SSH yang masih berfungsi sebelum menguji sesi baru.
