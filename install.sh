#!/usr/bin/env bash
set -e

echo "[*] Menginstal Vanguard v1.2..."

sudo cp vanguard /usr/local/bin/vanguard
sudo chmod +x /usr/local/bin/vanguard

mkdir -p ~/.config/vanguard
if [ ! -f ~/.config/vanguard/config.env ]; then
    cp config/config.env.example ~/.config/vanguard/config.env
    echo "[+] File konfigurasi dibuat di ~/.config/vanguard/config.env"
fi

echo "[+] Vanguard berhasil terpasang! Jalankan 'vanguard -v' untuk mengecek dependensi."
