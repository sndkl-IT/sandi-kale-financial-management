# SANDIKALE Financial Management

Aplikasi pembukuan SANDIKALE berbasis Next.js + Supabase (PostgreSQL). Konfigurasi proyek: **fresh start**, satu admin, dark professional UI, tahun buku awal 2027, mata uang IDR.

## Modul yang tersedia pada v0.3\n\n**Input Keuangan** adalah satu pintu input untuk pesanan customer, pembelian bahan, operasional, uang masuk, uang keluar, dan transaksi investor. Modul lain menampilkan hasil pengelompokan otomatis dari data yang sama. Untuk pesanan, cukup isi jumlah, harga jual per unit, dan HPP per unit; total harga jual, total HPP, estimasi laba kotor, DP, dan sisa tagihan dihitung otomatis.\n\n## Modul yang tersedia pada v0.3

1. **Dashboard** — omzet kas penjualan, beban operasional, HPP pemakaian bahan, laba operasional indikatif, saldo kas, piutang, dan stok menipis.
2. **Pesanan** — daftar pesanan dan hasil kalkulasi otomatis; input pesanan dilakukan melalui Input Keuangan. Nomor otomatis `SDK-0001`.
3. **Kas Harian** — buku kas yang otomatis menerima transaksi dari Input Keuangan, nomor otomatis `KT-00001`.
4. **Bahan & Stok** — master bahan, stok awal, batas minimum, pembelian, pemakaian dan penyesuaian. Pembelian stok memakai RPC database agar mutasi persediaan dan kas keluar tersimpan dalam satu transaksi database.
5. **Investor** — data investor, persentase bagi hasil, modal awal, setoran, pengembalian modal, dan pembagian hasil. Transaksi investor dicatat ke buku kas melalui fungsi database atomik dan saling ditautkan.
6. **Laporan** — rekap kas per tahun dan ekspor CSV.
7. **Penutupan Tahun** — snapshot ringkasan tahun buku. Belum mengunci periode.
8. **Pengaturan** — nama usaha, tahun buku, saldo kas awal dan modal awal.

## Menyiapkan Supabase

1. Buat project Supabase baru.
2. Buka **SQL Editor**, jalankan seluruh isi `supabase/schema.sql`.
3. Di **Authentication → Users → Add user**, buat user dengan konfigurasi berikut. Aktifkan opsi konfirmasi email / **Auto Confirm User** agar tidak memerlukan email sungguhan untuk akun login internal ini.
   - Email administrator Supabase Auth: `sandikalestore@gmail.com`
   - Password awal: PIN/password yang diberikan pemilik akun secara langsung.
   - Username yang dimasukkan pada halaman login website: `hairi`
4. Salin UUID user yang baru dibuat.
5. Di SQL Editor jalankan (ganti UUID):

```sql
insert into public.app_admins(user_id)
values ('UUID-USER-ADMIN-ANDA');
```

6. Pada Authentication → Settings, nonaktifkan **Allow new users to sign up** agar tidak ada pendaftaran publik.
7. Salin `.env.example` menjadi `.env.local`, lalu isi URL dan anon key dari Project Settings → API.
8. Jalankan:

```bash
npm install
npm run dev
```

Buka `http://localhost:3000`.

## Login admin SANDIKALE

Halaman login menerima username `hairi` dan memverifikasi password melalui akun Supabase Auth `sandikalestore@gmail.com`. Login kode OTP juga dikirim ke alamat tersebut jika SMTP Supabase dan template email OTP sudah dikonfigurasi. Akun harus sudah ada dan UUID-nya terdaftar di `public.app_admins`; pendaftaran publik tidak digunakan. Ganti password awal menjadi password unik yang kuat setelah login pertama. Jangan membagikan password melalui repository, chat, atau file konfigurasi.

## Deploy

Push source code ke GitHub, import repository ke Vercel, lalu tambahkan environment variables yang sama (`NEXT_PUBLIC_SUPABASE_URL` dan `NEXT_PUBLIC_SUPABASE_ANON_KEY`). Jangan pernah memasukkan `service_role` key ke frontend atau repository.

## Catatan penting akurasi pembukuan

- Pilihan fresh start berarti tidak ada transaksi dari workbook lama yang diimpor.
- Pesanan baru dibuat melalui Input Keuangan. Harga jual total dan HPP total dihitung sebagai jumlah × harga satuan. DP awal dapat dimasukkan pada form yang sama dan langsung ditautkan ke pesanan.
- Pembelian bahan dicatat sebagai persediaan dan arus kas keluar. Pemakaian bahan dicatat sebagai HPP menggunakan kuantitas × biaya satuan yang diinput pada mutasi pemakaian.
- Laba operasional dashboard merupakan hitungan berdasarkan kategori yang sudah dicatat. Pastikan semua beban dan biaya pemakaian bahan dimasukkan agar laporan akurat.
- Pembelian bahan diproses melalui fungsi database atomik `record_material_purchase`, sehingga stok dan kas keluar dicatat bersama atau sama-sama gagal.
- Ekspor laporan saat ini berupa CSV untuk buku kas, bukan laporan laba rugi final.
- Penutupan tahun hanya membuat snapshot dan belum mengunci atau memblokir transaksi periode lama.
- Versi ini masih perlu uji alur operasional dengan data percobaan, pemeriksaan hasil laporan, dan verifikasi konfigurasi deployment/email sebelum dijadikan satu-satunya catatan keuangan usaha.

## Struktur

- `app/` — UI dan modul aplikasi
- `lib/supabase.ts` — koneksi Supabase browser dengan anon key
- `supabase/schema.sql` — tabel, sequence nomor otomatis, view kalkulasi dan RLS admin-only
- `.env.example` — contoh konfigurasi


## Perencanaan pembagian laba

Menu **Pembagian Laba** menghitung estimasi laba bersih tahunan dari total pesanan yang tidak dibatalkan, HPP pesanan, dan pengeluaran kas operasional yang tercatat. Kebijakan awal yang disarankan: 10% cadangan pajak, 20% dana darurat, 30% reinvestasi, dan 40% kolam pembagian pemilik/investor. Persentase dapat diubah dan harus berjumlah 100%. Persentase investor aktif dibagi dari kolam pembagian tersebut; sisanya menjadi bagian pemilik. Angka ini adalah kebijakan perencanaan, bukan penetapan pajak atau kewajiban kontraktual. Pastikan semua biaya dicatat dan tinjau laporan bersama akuntan sebelum pembayaran laba.
