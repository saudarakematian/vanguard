# vanguard

Wrapper CLI modular buat otomatisasi *asset discovery* dan pemetaan *attack surface* biar nggak perlu ngulang-ngulang pipeline command manual tiap kali mulai ngoprek target baru.

Dibikin & dirawat oleh **[@saudarakematian](https://github.com/saudarakematian)**.

---

## Kenapa dibikin?
Daripada ribet nyambungin output `subfinder` ke `dnsx`, lanjut `httpx`, `katana`, `arjun`, sampai nyaring pola `gf` secara manual satu per satu, semuanya dijadiin satu pintu lewat `vanguard`. Tinggal lempar domain atau list target, hasilnya langsung tersusun rapi per folder lengkap dengan ringkasan `REPORT.md`.

## Fitur Utama
- **Modular (`-m`):** Bisa jalanin semua tahap sekaligus atau pilih spesifik (`subs`, `probe`, `crawl`, `params`, `js`, `fuzz`).
- **Multi-Target (`-l`):** Support single domain maupun batch list dari file.
- **Anti-Duplikat:** Pakai `anew` di tiap tahap, jadi aman kalau mau *resume* atau nambahin hasil scan baru.
- **Auto-Summary:** Otomatis bikin `REPORT.md` berisi rekap aset yang ketemu.
- **Auto-Cleanup:** File hasil modul yang kosong (`0 bytes`) otomatis dihapus di akhir proses biar folder hasil tetap bersih.
- **Webhook Ready (`-n`):** Bisa kirim notif ke Telegram atau Discord kalau scan panjang udah kelar.

---

## Instalasi Lengkap

### 1. Install Paket Dasar & Go (Debian / Ubuntu / Parrot / Kali)
Pastikan `go` (minimal v1.21+), `python3`, `jq`, `curl`, `ffuf`, dan `seclists` sudah terpasang:

```bash
sudo apt update && sudo apt install -y golang-go python3 python3-pip jq curl ffuf seclists git
```

Pastikan path binary Go sudah masuk ke `$PATH` di `~/.bashrc` atau `~/.zshrc`:
```bash
export PATH=$PATH:$(go env GOPATH)/bin
```

### 2. Install Dependensi Recon Tools
Pasang seluruh binary yang dipakai oleh modul-modul `vanguard`:

```bash
# Go-based tools
go install -v [github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest](https://github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest)
go install -v [github.com/projectdiscovery/dnsx/cmd/dnsx@latest](https://github.com/projectdiscovery/dnsx/cmd/dnsx@latest)
go install -v [github.com/projectdiscovery/httpx/cmd/httpx@latest](https://github.com/projectdiscovery/httpx/cmd/httpx@latest)
go install -v [github.com/projectdiscovery/katana/cmd/katana@latest](https://github.com/projectdiscovery/katana/cmd/katana@latest)
go install -v [github.com/lc/gau/v2/cmd/gau@latest](https://github.com/lc/gau/v2/cmd/gau@latest)
go install -v [github.com/tomnomnom/gf@latest](https://github.com/tomnomnom/gf@latest)
go install -v [github.com/tomnomnom/anew@latest](https://github.com/tomnomnom/anew@latest)
go install -v [github.com/brosck/mantra@latest](https://github.com/brosck/mantra@latest)

# Python-based tool (Arjun)
pip3 install arjun --break-system-packages
```

*(Opsional)* Pasang pola `gf` standar agar modul penyaringan parameter berjalan maksimal:
```bash
mkdir -p ~/.gf
git clone [https://github.com/1ndianl33t/Gf-Patterns](https://github.com/1ndianl33t/Gf-Patterns) /tmp/gf-patterns
mv /tmp/gf-patterns/*.json ~/.gf/
rm -rf /tmp/gf-patterns
```

### 3. Install Vanguard
Clone repositori ini dan jalankan `install.sh`:

```bash
git clone [https://github.com/saudarakematian/vanguard.git](https://github.com/saudarakematian/vanguard.git)
cd vanguard
chmod +x install.sh
./install.sh
```

Verifikasi bahwa semua dependensi sudah terbaca:
```bash
vanguard -v
```

---

## Konfigurasi (`config.env`)
Setelah instalasi, file konfigurasi otomatis dibuat di `~/.config/vanguard/config.env`. Kamu bisa menyesuaikan *rate limit* default, path *wordlist*, atau mengisi token webhook Telegram/Discord untuk fitur notifikasi (`-n`):

```env
DEFAULT_RATE=50
DEFAULT_THREADS=10
WORDLIST_DIR="/usr/share/seclists/Discovery/Web-Content/common.txt"

TELEGRAM_BOT_TOKEN=""
TELEGRAM_CHAT_ID=""
DISCORD_WEBHOOK_URL=""
```

---

## Penjelasan Modul (`-m`)

| Modul | Tool di Baliknya | Fungsi Utama | Output |
| :--- | :--- | :--- | :--- |
| **`subs`** | `subfinder` + `dnsx` | Mengumpulkan subdomain dari berbagai sumber pasif, lalu memvalidasi mana saja yang memiliki record DNS aktif. | `subs_raw.txt`, `subs.txt` |
| **`probe`** | `httpx` | Mengecek subdomain yang membuka layanan web (HTTP/HTTPS), membaca *status code*, judul halaman, dan teknologi server. | `live_urls.txt`, `live_details.txt` |
| **`crawl`** | `katana` + `gau` | Menjelajahi tautan aktif di halaman web (*crawling*) dan menarik riwayat URL dari arsip publik (Wayback/CommonCrawl). | `all_urls.txt` |
| **`params`** | `arjun` + `gf` + `jq` | Mencari parameter tersembunyi pada endpoint API/dinamis, menggabungkannya ke daftar URL, lalu memilahnya berdasarkan pola umum. | `params.txt`, `arjun.json`, `patterns/` |
| **`js`** | `grep` + `mantra` | Menyaring semua file JavaScript dari hasil *crawling* dan memindai kemungkinan adanya token atau *API key* yang terekspos. | `js_files.txt`, `js_secrets.txt` |
| **`fuzz`** | `ffuf` | Melakukan pencocokan direktori/file umum pada domain utama berdasarkan *wordlist* untuk melihat struktur path yang tersedia. | `ffuf_main.json` |

---

## Cara Pakai

```bash
# Tampilkan bantuan lengkap
vanguard -h

# Cek status dependensi & konfigurasi
vanguard -v

# Full recon pada satu target
vanguard -d target.com

# Jalankan modul tertentu saja dengan custom rate-limit
vanguard -d target.com -m subs,probe,js -r 30

# Simpan hasil ke direktori kustom
vanguard -d target.com -o /tmp/hasil_audit

# Batch scan banyak target dari file + kirim notifikasi saat selesai
vanguard -l scope.txt -n
```

---

## Struktur Output Target
Setiap target yang dipindai akan disimpan di `~/recon/<domain>/` (atau direktori kustom via `-o`) dengan susunan:

```text
~/recon/[target.com/](https://target.com/)
├── REPORT.md          # Ringkasan statistik aset
├── subs.txt           # Daftar subdomain valid (lolos DNS)
├── live_urls.txt      # Host HTTP/HTTPS aktif
├── live_details.txt   # Detail status code, title, & tech stack
├── all_urls.txt       # Gabungan seluruh URL & endpoint
├── params.txt         # URL yang memiliki parameter
├── js_files.txt       # Daftar aset JavaScript
└── patterns/          # Parameter terklasifikasi (xss, sqli, ssrf, idor, dll.)
```

---

## Disclaimer
Tool ini dibuat murni untuk keperluan edukasi, riset keamanan, dan pengujian pada aset yang memiliki izin resmi (*authorized scope*). Segala bentuk penyalahgunaan di luar tanggung jawab pembuat.
