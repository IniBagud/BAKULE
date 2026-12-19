# BAKULE

Aplikasi mobile _offline-first_ berbasis Flutter untuk mencatat sistem titip jual (konsinyasi) makanan harian keluarga ke agen penjual perorangan. Dirancang ringan dan praktis untuk mencatat stok keluar di pagi hari, memvalidasi setoran serta sisa produk di sore hari, hingga memantau performa penjualan tanpa bergantung pada koneksi internet.

## Fitur Utama (v1.0.0)

- **Beranda (Ringkasan Harian):** Menampilkan total uang masuk, total produk yang dibawa, total sisa layak jual, serta daftar agen yang bertransaksi pada hari tersebut beserta statusnya (`BERJALAN` / `SELESAI`).
- **Pencatatan Ambil Barang:** Mendukung jumlah agen yang dinamis setiap hari dan multi-produk dalam satu transaksi. Dilengkapi tombol **+ Tambah Agen Cepat** langsung di form agar tidak perlu berpindah menu.
- **Pelaporan Setoran & Cek Sisa:** Input jumlah terjual, sisa layak jual, dan sisa rusak per produk dengan validasi otomatis (`terjual + layak + rusak == dibawa`). Menghitung total uang wajib setor berdasarkan harga dasar secara otomatis.
- **Analitik & Performa Agen:** Filter laporan **Harian**, **Mingguan**, **Bulanan**, dan **Tahunan** untuk transaksi yang sudah selesai, lengkap dengan ringkasan produk terlaris dan peringkat performa masing-masing agen.
- **Master Data:** Pengelolaan daftar produk (nama & harga dasar) serta daftar agen penjual.

## Aturan Bisnis Utama

- Aplikasi hanya mencatat **harga dasar** produk (tidak mencatat harga jual agen).
- Nama produk dan harga dasar disimpan sebagai _snapshot_ saat transaksi dibuat agar riwayat lama tidak ikut berubah ketika master data diperbarui.
- Tidak menggunakan sistem jadwal atau absensi agen; Beranda hanya menampilkan agen yang aktif mengambil barang hari ini.
- Semua data disimpan secara lokal di perangkat (tanpa login, server, atau sinkronisasi cloud).

## Teknologi

- **Framework:** Flutter (Dart)
- **Penyimpanan Lokal:** `sqflite` (dan `sqflite_common_ffi` untuk pengujian di desktop)
- **Arsitektur:** Sederhana & modular (`models/`, `services/`, `screens/`)
