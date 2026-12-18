#!/usr/bin/env bash
set -euo pipefail
is_private_ipv4() {
  local ip="$1" a b c d extra
  IFS=. read -r a b c d extra <<< "$ip"
  [[ -z "${extra:-}" ]] || return 1
  for octet in "$a" "$b" "$c" "$d"; do
    [[ "$octet" =~ ^[0-9]{1,3}$ ]] || return 1
    (( 10#$octet <= 255 )) || return 1
  done
  (( (10#$a == 10) || (10#$a == 192 && 10#$b == 168) || (10#$a == 172 && 10#$b >= 16 && 10#$b <= 31) ))
}
read -r -p "IP privat target LAB milik kelompok: " TARGET
if ! is_private_ipv4 "$TARGET"; then echo "Ditolak: gunakan IPv4 privat lab."; exit 1; fi
read -r -p "Ketik LAB-OK untuk mengonfirmasi izin: " CONFIRM
[[ "$CONFIRM" == "LAB-OK" ]] || { echo "Dibatalkan."; exit 1; }
OUT="nmap-${TARGET}-$(date +%Y%m%d-%H%M%S).txt"
nmap -sV --top-ports 100 "$TARGET" -oN "$OUT"
echo "Hasil tersimpan di $OUT"
