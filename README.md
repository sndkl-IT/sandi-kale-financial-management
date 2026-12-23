# SANDIKALE Financial Management

Repository proyek aplikasi pembukuan SANDIKALE berbasis Next.js + Supabase.

## Konfigurasi proyek
- Fresh start: database baru, tanpa impor transaksi lama.
- Pengguna: satu administrator.
- Username aplikasi: `hairi`.
- Tahun buku awal: 2027.
- Mata uang: IDR.
- Antarmuka: dark professional.

## Source code dan instalasi
Paket source code v0.2 yang sudah disiapkan tersedia sebagai ZIP terverifikasi pada percakapan ChatGPT. Ekstrak paket tersebut ke root repository ini sebelum deployment.

Setelah source code tersedia:
1. Buat project Supabase baru.
2. Jalankan seluruh `supabase/schema.sql` di SQL Editor.
3. Buat user Supabase Auth dengan email internal `hairi@sandikale.local`, password kuat pilihan pemilik, dan Auto Confirm aktif.
4. Daftarkan UUID user ke `public.app_admins`:
   ```sql
   insert into public.app_admins(user_id) values ('UUID-USER-ADMIN-ANDA');
   ```
5. Isi environment variables `NEXT_PUBLIC_SUPABASE_URL` dan `NEXT_PUBLIC_SUPABASE_ANON_KEY` dari project Supabase.
6. Jalankan `npm install` lalu `npm run dev`.

Jangan commit password/PIN atau Supabase service-role key. Password awal yang pernah dibagikan harus diganti setelah login pertama.

## Deployment
Setelah source code berada di root repository, import repository ini ke Vercel dan atur environment variables Supabase. Pastikan build produksi berhasil sebelum dipakai untuk transaksi nyata.
