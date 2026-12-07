# Keuangan Keluarga

Pencatat keuangan keluarga kecil yang jalan di PC sendiri: catat pemasukan dan
pengeluaran, lihat ringkasan bulanan, dan buka dari HP mana pun di Wi-Fi rumah.
Semua data tersimpan di `data/finance.json` - tanpa cloud, tanpa akun.

![Platform: Windows](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)
![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

English: [README.md](README.md)

## Fitur

- Tambah entri pemasukan / pengeluaran dengan nominal, kategori, dan catatan.
- Ringkasan bulanan: pemasukan, pengeluaran, saldo, dan pengeluaran per kategori.
- Filter entri per bulan.
- Hapus entri.
- Web UI nyaman dipakai dari HP lewat jaringan rumah.

## Pemakaian

```powershell
.\Start-Finance.ps1                  # port 8767 + buka browser
.\Start-Finance.ps1 -Port 9000       # port lain
.\Start-Finance.ps1 -NoBrowser       # server saja (tes / CI)
.\Start-Finance.ps1 -FirewallRule    # izinkan port di firewall (Admin)
```

Buka `http://IP-PC:8767/` dari HP atau PC lain di jaringan yang sama.

## API

| Endpoint | Method | Body / query | Kegunaan |
| --- | --- | --- | --- |
| `/api/info` | GET | - | IP, port, hostname |
| `/api/entries` | GET | `?month=YYYY-MM` (opsional) | Daftar entri, terbaru dulu |
| `/api/entries` | POST | `{"type":"in\|out","amount":15000,"category":"Makan","note":"..."}` | Tambah entri |
| `/api/entries?id=<id>` | DELETE | - | Hapus entri |
| `/api/summary` | GET | `?month=YYYY-MM` (opsional) | Pemasukan, pengeluaran, saldo, per kategori |

## Konfigurasi

Tidak perlu config - port lewat parameter dan data ada di `data/finance.json`
(dibuat otomatis, tidak pernah di-commit).

## Kebutuhan

- PowerShell 5.1+ (sudah ada di Windows 10/11)
- Tanpa dependensi eksternal

## Tes

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-Finance.ps1
```

8 pemeriksaan: info, daftar kosong, tambah pengeluaran/pemasukan, hitungan
ringkasan, nominal tidak valid, hapus, halaman statis - semuanya di folder
sementara yang terisolasi.

## Privasi

Repo ini tidak berisi data pribadi. Entri asli Anda tetap di
`data/finance.json` di mesin Anda dan di-ignore git.

## Lisensi

[MIT](LICENSE) © Reffki Andrea Pratama
