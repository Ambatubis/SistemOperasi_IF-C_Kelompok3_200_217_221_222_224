#!/usr/bin/env bash
set -euo pipefail
cat > wordlist-lab.txt <<'WORDS'
123456
password
qwerty
admin123
WORDS
chmod 600 wordlist-lab.txt
echo "Wordlist dibuat: $(pwd)/wordlist-lab.txt"
echo "Pastikan password testuser pada target Unhardened adalah salah satu baris di atas."
