#!/usr/bin/env bash
set -e

sudo cp vanguard /usr/local/bin/vanguard
sudo chmod +x /usr/local/bin/vanguard

mkdir -p ~/.config/vanguard
if [ ! -f ~/.config/vanguard/config.env ]; then
    cp config/config.env.example ~/.config/vanguard/config.env
fi

echo "[+] Vanguard v1.0 berhasil diinstal. Jalankan 'vanguard -h' untuk melihat opsi."
