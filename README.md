# Keuangan Keluarga

Catatan pemasukan/pengeluaran rumah yang bisa dibuka dari HP di Wi-Fi rumah
(PowerShell murni di PC).

## Fitur

- Tambah pemasukan / pengeluaran: nominal, kategori, catatan, tanggal
- Ringkasan bulanan: total masuk, keluar, saldo, dan 5 kategori terbesar
- Filter per bulan atau lihat semua
- Tersimpan di `data/finance.json`

## Jalankan

```powershell
.\Start-Finance.bat
# atau
powershell -ExecutionPolicy Bypass -File .\Start-Finance.ps1
```

Buka `http://localhost:8767/` di PC atau `http://IP-PC:8767/` dari HP.
Jika HP tidak bisa terhubung: `.\Start-Finance.ps1 -FirewallRule` sebagai Administrator.

## API

| Endpoint | Method | Keterangan |
| --- | --- | --- |
| `/api/entries?month=2026-12` | GET | daftar transaksi |
| `/api/entries` | POST | `{type:"in"\|"out", amount, category, note, date}` |
| `/api/entries?id=` | DELETE | hapus |
| `/api/summary?month=` | GET | total + kategori |

## Sudah diuji

4 transaksi (gaji + belanja + listrik): ringkasan Desember = masuk 5.000.000,
keluar 445.000, saldo 4.555.000, kategori Belanja 370.000 & Listrik 75.000.
Filter bulan bekerja (Desember 4, Januari 0), nominal 0 ditolak 400, hapus
mengurangi daftar (4 → 3).

## Batasan

- Tanpa autentikasi - LAN rumah terpercaya saja.
- Satu file JSON untuk seluruh keluarga; edit bersamaan dari dua HP dimenangkan request terakhir.
