# SANDIKALE Financial Management

Sistem pembukuan internal SANDIKALE berbasis Next.js, Supabase PostgreSQL, dan GitHub Pages.

## Cara kerja usaha yang didukung

SANDIKALE menerima pesanan sesuai permintaan customer (warna, ukuran, jumlah), menerima DP, membeli kaos polos/bahan sesuai pesanan, memproduksi, lalu menerima pelunasan. DP dicatat sebagai uang muka pelanggan, bukan laba. Pembelian bahan dapat ditautkan ke pesanan. Pemakaian bahan produksi dicatat sebagai HPP aktual agar biaya tidak dihitung dua kali.

## Modul aplikasi

1. **Dashboard** — ringkasan omzet, pengeluaran, laba operasional tercatat, saldo kas, piutang, dan stok menipis.
2. **Input Keuangan** — satu pintu untuk pesanan, pelunasan, pembelian bahan, biaya operasional, pemasukan/pengeluaran lain, dan transaksi investor.
3. **Pesanan** — nomor pesanan otomatis, rincian ukuran dengan harga jual per ukuran, DP, pelunasan, sisa tagihan, biaya, dan estimasi laba per pesanan.
4. **Kas Harian** — buku kas yang terhubung ke transaksi dari modul lain; transaksi otomatis yang terkait pesanan/stok/investor diperbaiki dari modul asal.
5. **Bahan & Stok** — master bahan, stok awal, batas minimum, pembelian, pemakaian produksi, dan penyesuaian stok.
6. **Arus Kas** — pemasukan, pengeluaran, saldo, tren bulanan, dan perkiraan daya tahan kas.
7. **Pembagian Laba** — simulasi alokasi cadangan pajak, dana darurat, reinvestasi, dan kolam pembagian pemilik/investor.
8. **Investor** — data investor, persentase bagi hasil, setoran modal, pengembalian modal, dan pembagian hasil.
9. **Laporan** — unduh Excel (.xlsx) dengan lembar Arus Kas, Ringkasan Kategori, Daftar Pesanan, dan Rincian Ukuran.
10. **Penutupan Tahun** — snapshot laporan tahunan; saat ini belum mengunci transaksi.
11. **Pengaturan** — nama usaha, tahun buku, saldo kas awal, dan modal awal.
12. **Panduan** — petunjuk penggunaan dan aturan pencatatan.

## Alur harian yang disarankan

1. Catat pesanan customer di **Input Keuangan → Pesanan customer**. Isi setiap ukuran, jumlah, harga jual per ukuran, HPP estimasi per kaos, dan DP jika sudah diterima.
2. Catat pembelian kaos polos/bahan melalui **Pembelian bahan**. Pilih pesanan terkait agar arus kas keluar dan stok dapat ditelusuri.
3. Saat bahan benar-benar dipakai, catat **Pemakaian produksi** dan pilih pesanan terkait. Gunakan biaya satuan aktual.
4. Catat biaya produksi/operasional melalui **Biaya operasional**. Pilih pesanan terkait jika biaya tersebut khusus untuk satu pesanan.
5. Saat customer membayar sisa tagihan, gunakan **Pelunasan pesanan** dan pilih nomor order. Jangan catat pembayaran order sebagai pemasukan umum.
6. Periksa **Dashboard**, **Arus Kas**, dan **Laporan** secara berkala. Cocokkan saldo aplikasi dengan kas fisik dan rekening bank.

## Aturan penting agar laporan akurat

- DP adalah uang muka pelanggan, bukan laba.
- Jangan mencatat satu pembayaran dua kali.
- Pembelian bahan adalah arus kas keluar dan penambah stok; HPP timbul saat bahan dipakai untuk produksi.
- Hindari menghitung pembelian bahan sebagai HPP sekaligus menghitung pemakaiannya sebagai HPP.
- Untuk biaya khusus pesanan, tautkan transaksi ke pesanan yang benar.
- Batalkan transaksi manual dengan fitur Reset agar jejak audit tetap tersimpan.
- Angka pembagian laba merupakan kebijakan perencanaan internal, bukan perhitungan pajak resmi atau pengganti pemeriksaan akuntan.

## Login dan keamanan

- Akses hanya untuk akun administrator yang telah dibuat di Supabase Auth dan didaftarkan pada `public.app_admins`.
- Pendaftaran publik harus tetap dinonaktifkan.
- Gunakan password kuat dan ganti PIN/password awal setelah login pertama.
- Jangan pernah menyimpan password, service-role key, atau secret key di GitHub maupun kode frontend.
- Tabel bisnis memakai Row Level Security. View laporan harus menggunakan `security_invoker` agar tetap mengikuti kebijakan RLS.

## Deployment

Aplikasi saat ini dipublikasikan melalui GitHub Pages dari branch `main`. Setiap perubahan yang berhasil di-push akan menjalankan workflow build dan deployment.

- Aplikasi: https://sndkl-it.github.io/sandi-kale-financial-management/
- Repository: https://github.com/sndkl-IT/sandi-kale-financial-management

Konfigurasi publik Supabase yang dipakai di browser adalah project URL dan publishable/anon key. Jangan gunakan service-role key pada browser.

## Catatan operasional

Lakukan uji alur menggunakan transaksi percobaan yang jelas sebelum menjadikan aplikasi sebagai satu-satunya catatan pembukuan. Periksa hasil Excel, stok, saldo kas, piutang, dan laba pesanan setelah setiap perubahan besar. Simpan ekspor laporan secara berkala sebagai arsip.


## Edit, hapus, dan reset pembukuan

- Di **Kas Harian**, transaksi manual dapat diedit. Tombol **Hapus** membatalkan transaksi secara aman (soft delete), sehingga jejak audit tetap tersedia dan transaksi tidak lagi masuk laporan.
- Transaksi yang berasal dari pesanan, pembelian bahan, atau investor harus diperbaiki dari modul asal agar saldo pesanan, stok, dan buku kas tetap konsisten.
- Di **Pengaturan**, tombol **Reset Pembukuan & Mulai dari Awal** menghapus transaksi kas, pesanan, rincian ukuran, mutasi stok, transaksi investor, biaya operasional, dan penutupan tahun. Saldo awal kas/modal serta modal awal investor direset ke nol.
- Reset mempertahankan akun admin, daftar bahan, daftar investor, identitas usaha, dan kebijakan pembagian laba. Tindakan memerlukan frasa konfirmasi tepat dan persetujuan kedua.
- Reset tidak dapat dibatalkan. Ekspor laporan Excel terlebih dahulu jika data lama perlu disimpan.
