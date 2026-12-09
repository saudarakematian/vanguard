#!/bin/bash

# Validasi argumen domain
if [ -z "$1" ]; then
    echo "Penggunaan: autorecon.sh <domain.com>"
    exit 1
fi

TARGET=$1
OUTDIR="$HOME/recon/$TARGET"

# Verifikasi ketersediaan tools
for cmd in subfinder httpx katana gau anew; do
    if ! command -v "$cmd" &> /dev/null; then
        echo "[!] Error: $cmd tidak ditemukan di PATH."
        exit 1
    fi
done

mkdir -p "$OUTDIR"
cd "$OUTDIR" || exit 1

echo "[*] Memulai enumerasi aset untuk: $TARGET"
echo "[*] Direktori output: $OUTDIR"

# 1. Enumerasi Subdomain Pasif
echo "[1/4] Mengumpulkan subdomain dengan subfinder..."
subfinder -d "$TARGET" -all -silent | anew subs.txt > /dev/null
echo "      Total subdomain ditemukan: $(wc -l < subs.txt)"

# 2. HTTP Probing & Deteksi Teknologi
echo "[2/4] Memeriksa host aktif dengan httpx..."
httpx -l subs.txt -title -tech-detect -status-code -silent -o live_details.txt > /dev/null
httpx -l subs.txt -silent | anew live_urls.txt > /dev/null
echo "      Total host aktif: $(wc -l < live_urls.txt)"

# 3. Crawling & Pengumpulan URL Historis
echo "[3/4] Mengumpulkan endpoint dengan katana dan gau..."
katana -list live_urls.txt -d 3 -jc -silent | anew all_urls.txt > /dev/null
gau "$TARGET" --subs | anew all_urls.txt > /dev/null
echo "      Total URL terkumpul: $(wc -l < all_urls.txt)"

# 4. Filtering & Kategorisasi URL
echo "[4/4] Menyaring parameter dan ekstensi file..."

# URL dengan parameter query
grep "=" all_urls.txt | sort -u > params.txt

# File JavaScript
grep -iE "\.js(\?|$)" all_urls.txt | sort -u > js_files.txt

# File konfigurasi, arsip, atau dokumen statis
grep -iE "\.(env|sql|bak|zip|tar|gz|log|conf|config|json|xml|pdf|xlsx)(\?|$)" all_urls.txt | sort -u > sensitive_ext.txt

# Kategorisasi parameter umum
grep -iE "(q|s|search|query|keyword|msg|name|error)=" params.txt > param_reflection.txt
grep -iE "(url|next|redirect|dest|target|return|goto|continue)=" params.txt > param_redirect.txt
grep -iE "(file|page|path|include|doc|template|folder)=" params.txt > param_path.txt

echo ""
echo "[+] Selesai! Ringkasan hasil di $OUTDIR:"
wc -l subs.txt live_urls.txt all_urls.txt params.txt js_files.txt sensitive_ext.txt

# --- Konfigurasi Notifikasi Telegram ---
BOT_TOKEN="9133014224:AAEA3BgXCaFAahm3izJVuTB1OtayHfQqp8k"
CHAT_ID="9195233039"

PESAN="✅ *Recon Selesai:* \$TARGET\
• Subdomain: $(wc -l < subs.txt)
• Host Aktif: $(wc -l < live_urls.txt)
• Total URL: $(wc -l < all_urls.txt)
• Parameter: $(wc -l < params.txt)
• File JS: $(wc -l < js_files.txt)"

# Kirim ringkasan teks ke HP
curl -s -X POST "https://api.telegram.org/bot${BOT_TOKEN}/sendMessage" \
     -d chat_id="${CHAT_ID}" \
     -d parse_mode="Markdown" \
     --data-urlencode "text=${PESAN}" > /dev/null

# (Opsional) Kirim langsung file live_details.txt ke Telegram jika ukurannya tidak kosong
if [ -s live_details.txt ]; then
    curl -s -F chat_id="${CHAT_ID}" \
         -F document=@"live_details.txt" \
         -F caption="Daftar host aktif & tech stack: $TARGET" \
         "https://api.telegram.org/bot${BOT_TOKEN}/sendDocument" > /dev/null
fi
