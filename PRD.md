# PRD: Aplikasi Catat Titip Jual (Konsinyasi Keluarga) Bernama **BAKULE**

## 1. Ringkasan Proyek

Aplikasi mobile offline-first berbasis Flutter untuk mencatat pembagian stok makanan harian kepada agen penjual perorangan dan memvalidasi setoran uang serta sisa produk di akhir hari.

## 2. Pengguna Target

- **Pemilik / Keluarga (User Tunggal):** Orang yang memproduksi makanan, menyerahkan stok pagi hari ke agen, dan mengecek laporan setoran sore hari.
- _Catatan:_ Agen penjual tidak menggunakan aplikasi ini.

## 3. Kebutuhan Fungsional (MVP)

### A. Master Data

- **Manajemen Produk:** Tambah, edit, dan hapus data makanan beserta `harga_dasar`.
- **Manajemen Agen:** Tambah, edit, dan hapus data agen penjual (`nama_agen`, `no_hp` opsional).
- **Tambah Agen Cepat:** Tersedia tombol `+ Tambah Agen Cepat` langsung di dalam form Ambil Barang untuk efisiensi saat ada agen baru datang.

### B. Pencatatan Ambil Barang (Pagi)

- Memilih 1 agen penjual (jumlah agen per hari bersifat dinamis; tidak ada fitur absensi/jadwal).
- Memilih 1 atau lebih jenis produk makanan sekaligus untuk agen tersebut dalam satu transaksi.
- Menginput `qty_bawa` untuk masing-masing produk.
- Menyimpan snapshot `nama_produk` dan `harga_dasar` saat transaksi dibuat (agar jika harga dasar diubah di kemudian hari, riwayat lama tidak ikut berubah).
- Status awal transaksi: `BERJALAN`.

### C. Pelaporan Setoran & Cek Sisa (Sore)

- User memilih transaksi agen yang masih berstatus `BERJALAN`.
- Untuk setiap produk yang dibawa, user mengisi:
  - `qty_terjual`
  - `qty_sisa_layak` (bisa dijual kembali esok hari)
  - `qty_sisa_rusak` (tidak layak jual / rugi)
- **Validasi Wajib:** Aplikasi tidak boleh menyimpan laporan sebelum untuk _setiap item_ terpenuhi: `qty_terjual + qty_sisa_layak + qty_sisa_rusak == qty_bawa`.
- **Perhitungan Otomatis:** Total wajib setor = jumlah dari (`qty_terjual * harga_dasar`) untuk semua item dalam transaksi tersebut.
- Setelah disimpan, status berubah menjadi `SELESAI`.

### E. Analitik & Performa Agen (Tab Khusus)

- **Filter Periode:** Segmented button / chip di bagian atas untuk memilih rentang waktu: **Harian**, **Mingguan**, **Bulanan**, dan **Tahunan** (default: Harian).
- **Ringkasan Penjualan (hanya menghitung transaksi berstatus `SELESAI`):**
  - Total Uang Masuk (`qty_terjual * harga_dasar`).
  - Total Produk Dibawa, Total Terjual, Total Sisa Layak, dan Total Sisa Rusak.
  - Persentase Terjual keseluruhan: `(Total Terjual / Total Dibawa) * 100%`.
- **Produk Terlaris:** Daftar ringkas produk diurutkan dari jumlah `qty_terjual` tertinggi pada periode terpilih.
- **Performa per Agen:**
  - Daftar agen yang pernah bertransaksi pada periode tersebut, diurutkan dari **Total Setoran (Rp)** atau **Persentase Laku** tertinggi.
  - Tiap kartu agen menampilkan: Nama Agen, Jumlah Hari/Sesi Jualan, Total Dibawa vs Terjual, Persentase Laku (mis. `85%`), Total Sisa Rusak, dan Total Uang Setoran.
- **Aturan Visualisasi:** Cukup gunakan kartu angka, daftar berperingkat, dan `LinearProgressIndicator` bawaan Flutter untuk persentase (tidak wajib pasang _library_ chart pihak ketiga yang berat kecuali diminta).

### D. Beranda (Ringkasan Harian)

- Menampilkan 3 metrik hari ini:
  1. Total Uang Masuk (dari transaksi `SELESAI`)
  2. Total Produk Dibawa
  3. Total Sisa Layak
- Menampilkan daftar agen yang memiliki transaksi _pada tanggal hari ini saja_ beserta statusnya (`BERJALAN` / `SELESAI`).
- Tombol aksi utama: `+ Catat Ambil Barang`.

## 4. Batasan Teknis

- **Framework:** Flutter (Dart).
- **Penyimpanan:** Lokal di perangkat saja (`sqflite` atau `shared_preferences` / JSON lokal).
- **State Management:** `setState` atau `Provider` sederhana. Dilarang menggunakan Clean Architecture, BLoC, atau Riverpod.
- **Navigasi:** `BottomNavigationBar` dengan 3 tab utama: **Beranda**, **Analitik**, dan **Master Data**.

## 5. Out-of-Scope (DILARANG DIBUAT)

- Fitur login, register, atau autentikasi pengguna.
- Backend / server / sinkronisasi cloud.
- Pencatatan harga jual agen atau perhitungan keuntungan agen.
- Fitur jadwal/absensi agen.
- Grafik interaktif kompleks (multi-axis, zoom, export gambar), perbandingan _year-over-year_ otomatis, dan proyeksi/prediksi AI.

## 6. Aturan Kerja untuk Agen AI (Antigravity)

- Selalu rujuk PRD ini sebelum menulis kode.
- Kerjakan satu fitur / satu file per prompt.
- Jangan melakukan refactoring atau mengubah file yang tidak diminta.
