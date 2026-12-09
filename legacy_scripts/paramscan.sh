#!/bin/bash

if [ -z "$1" ]; then
    echo "Penggunaan: paramscan.sh <file_daftar_url.txt> [folder_output]"
    exit 1
fi

INPUT_FILE=$1
OUTDIR=${2:-"$HOME/recon/paramscan_$(date +%Y%m%d_%H%M%S)"}

if [ ! -f "$INPUT_FILE" ]; then
    echo "[!] Error: File '$INPUT_FILE' tidak ditemukan."
    exit 1
fi

mkdir -p "$OUTDIR"

echo "[*] Memulai enumerasi parameter untuk: $INPUT_FILE"
echo "[*] Output disimpan di             : $OUTDIR"

# 1. Bersihkan URL dari query string lama & duplikat agar Arjun efisien
cut -d'?' -f1 "$INPUT_FILE" | sort -u > "$OUTDIR/clean_endpoints.txt"
echo "[1/3] Total endpoint unik siap uji: $(wc -l < "$OUTDIR/clean_endpoints.txt")"

# 2. Jalankan Arjun untuk menemukan parameter tersembunyi
echo "[2/3] Menjalankan Arjun..."
arjun -i "$OUTDIR/clean_endpoints.txt" -t 5 --stable -oJ "$OUTDIR/arjun_raw.json" > /dev/null 2>&1

# 3. Ekstrak hasil JSON Arjun ke format URL & kategorisasi pola
echo "[3/3] Mengekstrak & menyaring parameter..."
if [ -s "$OUTDIR/arjun_raw.json" ]; then
    # Format ringkas: URL -> param1, param2
    jq -r 'to_entries[] | "\(.key) -> \(.value.params | join(", "))"' "$OUTDIR/arjun_raw.json" > "$OUTDIR/summary_params.txt"

    # Format URL lengkap dengan placeholder nilai untuk audit lanjutan
    jq -r 'to_entries[] | .key as $url | .value.params[] | "\($url)?\(.)=1"' "$OUTDIR/arjun_raw.json" | sort -u > "$OUTDIR/discovered_urls.txt"

    # Kategorisasi pola parameter (jika gf terpasang)
    if command -v gf &> /dev/null; then
        gf xss "$OUTDIR/discovered_urls.txt" | sort -u > "$OUTDIR/cat_reflection.txt"
        gf ssrf "$OUTDIR/discovered_urls.txt" | sort -u > "$OUTDIR/cat_redirect_ssrf.txt"
        gf idor "$OUTDIR/discovered_urls.txt" | sort -u > "$OUTDIR/cat_idor.txt"
        gf lfi "$OUTDIR/discovered_urls.txt" | sort -u > "$OUTDIR/cat_path_lfi.txt"
    fi
fi

# Hapus file kosong agar direktori tetap rapi
find "$OUTDIR" -type f -empty -delete

echo ""
echo "[+] Selesai! Hasil tersimpan di $OUTDIR:"
ls -lh "$OUTDIR"
