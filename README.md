# SANDIKALE Financial Management

Aplikasi pembukuan SANDIKALE berbasis Next.js + Supabase (PostgreSQL).

## Paket source code
Unduh `SANDIKALE_FINANCIAL_MANAGEMENT_GITHUB.zip` dari repository ini, lalu ekstrak. Folder proyek di dalam ZIP berisi aplikasi Next.js dan skema database Supabase.

## Konfigurasi
- Mode data: fresh start (database kosong)
- Pengguna: satu administrator
- Username aplikasi: `hairi`
- Tahun buku awal: 2027
- Mata uang: IDR
- UI: dark professional

## Instalasi
1. Ekstrak ZIP.
2. Buat project Supabase baru.
3. Jalankan seluruh `supabase/schema.sql` di SQL Editor.
4. Buat user Supabase Auth dengan email internal `hairi@sandikale.local`, password yang ditetapkan pemilik, dan Auto Confirm aktif.
5. Masukkan UUID user ke tabel admin:
   ```sql
   insert into public.app_admins(user_id) values ('UUID-USER-ADMIN-ANDA');
   ```
6. Salin `.env.example` menjadi `.env.local` dan isi URL serta anon key Supabase.
7. Jalankan `npm install`, kemudian `npm run dev`.

Jangan menyimpan password/PIN atau Supabase service-role key di repository. Ganti password awal setelah login pertama. Detail lengkap ada di README di dalam ZIP.

## Deployment
Import repository ini ke Vercel setelah source code diekstrak dan di-commit ke root repository. Tambahkan `NEXT_PUBLIC_SUPABASE_URL` dan `NEXT_PUBLIC_SUPABASE_ANON_KEY` sebagai environment variables.
