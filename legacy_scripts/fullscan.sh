#!/bin/bash

if [ -z "$1" ]; then
    echo "Penggunaan: fullscan.sh <domain.com>"
    exit 1
fi

TARGET=$1
OUTDIR="$HOME/recon/$TARGET"
WORDLIST="/usr/share/seclists/Discovery/Web-Content/common.txt"

# Cek ketersediaan seluruh binary
REQUIRED_TOOLS=(subfinder dnsx subzy httpx katana gau arjun gf dalfox mantra nuclei ffuf jq anew)
for cmd in "${REQUIRED_TOOLS[@]}"; do
    if ! command -v "$cmd" &> /dev/null; then
        echo "[!] Warning: $cmd tidak ditemukan di PATH. Beberapa tahap mungkin dilewati."
    fi
done

mkdir -p "$OUTDIR/ffuf"
cd "$OUTDIR" || exit 1

echo "=========================================================="
echo "[*] FULL AUTOMATED RECON & AUDIT PIPELINE : $TARGET"
echo "[*] Direktori Output                      : $OUTDIR"
echo "=========================================================="

# TAHAP 1: Subdomain Enumeration & DNS Resolution
echo "[1/8] Enumerasi & validasi DNS subdomain (subfinder + dnsx)..."
subfinder -d "$TARGET" -all -silent | anew subs_raw.txt > /dev/null
dnsx -l subs_raw.txt -silent | anew subs.txt > /dev/null
echo "      -> $(wc -l < subs.txt) subdomain valid ditemukan."

# TAHAP 2: Subdomain Takeover Check
echo "[2/8] Memeriksa potensi subdomain takeover (subzy)..."
if command -v subzy &> /dev/null && [ -s subs.txt ]; then
    subzy run --targets subs.txt --hide_fails > subzy_results.txt 2>/dev/null
fi

# TAHAP 3: HTTP Probing & Tech Detection
echo "[3/8] Memeriksa host aktif (httpx)..."
httpx -l subs.txt -title -tech-detect -status-code -rl 50 -silent -o live_details.txt > /dev/null
httpx -l subs.txt -rl 50 -silent | anew live_urls.txt > /dev/null
echo "      -> $(wc -l < live_urls.txt) host aktif."

if [ ! -s live_urls.txt ]; then
    echo "[!] Tidak ada host aktif yang merespons. Proses dihentikan."
    exit 0
fi

# TAHAP 4: Crawling & Historical URLs
echo "[4/8] Mengumpulkan endpoint & file JS (katana + gau)..."
katana -list live_urls.txt -d 3 -jc -rl 50 -silent | anew all_urls.txt > /dev/null
gau "$TARGET" --subs | anew all_urls.txt > /dev/null
echo "      -> $(wc -l < all_urls.txt) total URL terkumpul."

# TAHAP 5: Ekstraksi Parameter Tersembunyi (Arjun)
echo "[5/8] Mencari parameter tersembunyi pada endpoint dinamis (arjun)..."
cut -d'?' -f1 all_urls.txt | grep -iE "(/api/|/v[0-9]+/|\.php|\.aspx|\.jsp)" | sort -u | head -n 30 > clean_endpoints.txt
if command -v arjun &> /dev/null && [ -s clean_endpoints.txt ]; then
    arjun -i clean_endpoints.txt -t 5 --stable -oJ arjun_results.json > /dev/null 2>&1
    if [ -s arjun_results.json ]; then
        jq -r 'to_entries[] | .key as $url | .value.params[] | "\($url)?\(.)=1"' arjun_results.json | anew all_urls.txt > /dev/null
    fi
fi

# TAHAP 6: Filtering Parameter (gf) & Audit File JS (mantra)
echo "[6/8] Menyaring pola parameter (gf) & memindai file JS (mantra)..."
grep "=" all_urls.txt | sort -u > params.txt
grep -iE "\.js(\?|$)" all_urls.txt | sort -u > js_files.txt

if command -v gf &> /dev/null && [ -s all_urls.txt ]; then
    gf xss all_urls.txt | sort -u > gf_xss.txt
    gf sqli all_urls.txt | sort -u > gf_sqli.txt
    gf ssrf all_urls.txt | sort -u > gf_ssrf.txt
    gf idor all_urls.txt | sort -u > gf_idor.txt
    gf lfi all_urls.txt | sort -u > gf_lfi.txt
fi

if command -v mantra &> /dev/null && [ -s js_files.txt ]; then
    cat js_files.txt | mantra -s > mantra_secrets.txt 2>/dev/null
fi

# TAHAP 7: Vulnerability & XSS Validation Scan (Nuclei + Dalfox)
echo "[7/8] Memindai kerentanan (nuclei) & validasi refleksi XSS (dalfox)..."
nuclei -l live_urls.txt -severity low,medium,high,critical -rl 50 -silent -o nuclei_hosts.txt
if [ -s js_files.txt ]; then
    nuclei -l js_files.txt -t "$HOME/nuclei-templates/http/exposures/" -rl 50 -silent -o nuclei_js.txt
fi

if command -v dalfox &> /dev/null && [ -s gf_xss.txt ]; then
    dalfox file gf_xss.txt --worker 10 --delay 100 --silence -o dalfox_xss.txt 2>/dev/null
fi

# TAHAP 8: Fuzzing Direktori Utama (ffuf)
echo "[8/8] Fuzzing direktori umum pada domain utama (ffuf)..."
MAIN_URL=$(grep -E "^https?://(www\.)?$TARGET$" live_urls.txt | head -n 1)
if [ -n "$MAIN_URL" ] && [ -f "$WORDLIST" ]; then
    ffuf -u "$MAIN_URL/FUZZ" -w "$WORDLIST" -mc 200,204,301,302,307,401,403 -rate 50 -s -o "$OUTDIR/ffuf/main_common.json" > /dev/null
fi

# Hapus file sementara yang kosong
find "$OUTDIR" -type f -empty -delete

echo ""
echo "=========================================================="
echo "[+] FULLSCAN SELESAI! Ringkasan file hasil di $OUTDIR:"
ls -lh "$OUTDIR"
echo "=========================================================="
