# KostKu — tahap polish Dara (sebelum merge)
Paket tambahan, BUKAN pengganti paket final Dara sebelumnya. Baseline main e57a593 + paket Dara 003 + 12 lint fixes yang sudah lulus 100 test pada laptop. Jangan install pada main, Amel atau Arel. Tidak menjalankan SQL otomatis.

## Perubahan
- Jelajah: karakter ilustrasi asli KostKu dalam banner sage yang ringkas (bukan gambar properti unggahan), teks pendek, transisi masuk singkat, pencarian, favorit, filter, peta dan foto properti tetap dipertahankan.
- Pemilik: ringkasan jumlah properti dipublikasikan/draft, metric kamar asli, label navigasi desktop; tidak mengubah CRUD/sinkronisasi stok.
- Aktivitas: ringkasan jumlah pengajuan/sewa aktif/tagihan belum lunas berdasarkan data yang dimuat, kartu empty state dan CTA yang benar, bukan angka dummy.
- Penyewa dan pemilik: edit nama/nomor telepon/alamat, tampilan read-back dari server, foto profil galeri/kamera di perangkat Android/iOS, pratinjau, ganti/hapus foto, inisial saat foto belum ada, pesan sukses hanya setelah penyimpanan dikonfirmasi, error/retry.
- Email dan peran tetap tidak diedit, admin tetap profil read-only. Foto hanya terlihat pemilik akun. Nama dalam kontrak/riwayat sewa lama tetap snapshot historis.
- Foto disimpan pada bucket Supabase privat `kostku-profile-avatars`, nama file berversi, maksimal 2 MB; JPG/PNG/WebP. Perubahan profil menggunakan RPC dan RLS yang sama untuk penyewa dan pemilik. Tabel tenant_details digunakan juga untuk owner, tanpa menghapus data existing. Tidak ada perubahan dependency, setup Android/JDK, data properti atau migrasi 003.

## 1. Simpan checkpoint lokal (jangan push)
Tutup Flutter dengan q di terminal. Di PowerShell:

```powershell
cd "$env:USERPROFILE\kostku"
git status --short --branch
git diff --check
git add lib/modules/home/account_home_view.dart lib/core/services/rental_service.dart lib/modules/rental/ docs/finalization_acceptance.md supabase/migrations/003_kostku_rental.sql test/modules/rental/
git diff --cached --stat
git commit -m "feat: prepare rental and account activity baseline"
git status --short
```

Hanya jika status cocok dengan pekerjaan Dara sebelumnya (bukan perubahan lain), lanjutkan. Commit ini hanya checkpoint lokal pada feature/final-dara, belum PR/merge/push.

## 2. Instal revisi
Setelah ZIP diunduh ke Downloads:

```powershell
Expand-Archive -LiteralPath "$env:USERPROFILE\Downloads\KostKu-Dara-Polish.zip" -DestinationPath "$env:USERPROFILE\Downloads" -Force
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\Downloads\KostKu-Dara-Polish\Install-KostKuPolish.ps1" -ProjectRoot (Get-Location).Path
```

Installer memvalidasi branch, Git bersih, pola edit yang cukup spesifik dan file baru; menyimpan backup, lalu format, pub get, analyze (strict) dan test. Jika preflight berhenti, tidak ada file yang diubah. Jangan menimpa manual. Jika analisis/test gagal, kirim log lalu perbaiki; tidak menjalankan migrasi sebelum lulus. Jika hanya lint curly braces, gunakan dart fix --dry-run --code=curly_braces_in_flow_control_structures lalu dart fix --apply --code=curly_braces_in_flow_control_structures dan ulang format/analyze/test.

## 3. Migration 004 (setelah semua tes lulus)
Gunakan proyek pengembangan Supabase yang sama (003 sudah berhasil). Cadangkan DB dan Storage, uji di lingkungan test. Jangan ulangi 003.
- Periksa `select to_regclass('public.kostku_tenant_details');` hasil harus tersedia.
- Periksa `select id,public from storage.buckets where id='kostku-profile-avatars';` harus 0 rows sebelum instalasi.
- Salin simulasi SQL berikut dari PowerShell dan jalankan di SQL Editor terlebih dahulu (baris akhir rollback):

```powershell
$sql = Get-Content -LiteralPath ".\supabase\migrations\004_kostku_account_profile.sql" -Raw
if ($sql -notmatch '(?i)commit;\s*$') { throw "Periksa akhir file SQL." }
Set-Clipboard -Value ($sql -replace '(?i)commit;\s*$', 'rollback;')
```

Jika simulasi sukses dan database memang lingkungan pengujian yang telah dicadangkan, salin file asli untuk migrasi permanen (baris akhir commit):

```powershell
Set-Clipboard -Value (Get-Content -LiteralPath ".\supabase\migrations\004_kostku_account_profile.sql" -Raw)
```

Jalankan sekali. Periksa:
```sql
select id, public, file_size_limit
from storage.buckets where id='kostku-profile-avatars';
select column_name from information_schema.columns
where table_schema='public' and table_name='kostku_tenant_details'
and column_name='avatar_path';
select proname, prosecdef, has_function_privilege('authenticated',p.oid,'EXECUTE') authenticated_access,
has_function_privilege('anon',p.oid,'EXECUTE') anonymous_access
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and proname='kostku_edit_account_profile';
select policyname, cmd from pg_policies
where schemaname='storage' and tablename='objects' and policyname like 'kostku_avatar_%';
```
Bucket private (public false), limit 2097152 bytes, kolom avatar_path, satu RPC authenticated true/anon false, tiga kebijakan Storage. Ini cek konfigurasi, belum membuktikan kebijakan RLS dengan akun nyata.

## 4. Uji manual sebelum merge
1. Jalankan kembali Flutter web dengan Dart Define Supabase sama. Katalog harus memiliki ilustrasi selalu sama, baik kosong maupun penuh. Foto properti asli hanya pada kartu/detail. Uji lebar 320, 375, 768 dan desktop; pastikan tidak overflow. Cari dan filter tetap berfungsi.
2. Penyewa: buka profil, cek nomor/alamat lama masih ada. Edit nama, nomor, alamat, pilih foto uji yang tidak memuat data pribadi; preview; simpan; cek pesan sukses dan seluruh field tampak. Muat ulang, keluar-masuk semestinya foto dan field tetap ada. Ganti foto, hapus foto; ulang muat ulang.
3. Pemilik: ulang alur yang sama. Foto profil harus milik akun sendiri, bukan foto penyewa atau foto kost. Email/peran tidak editable. Keluar/batal keluar masih berfungsi.
4. Isolasi: lakukan dua akun pada browser/incognito; cek profil A tidak terlihat di B. Untuk keamanan nyata, pastikan permintaan storage untuk objek milik A saat login B ditolak oleh RLS (jangan menampilkan private path/ID pada screenshot yang dibagikan).
5. Putus jaringan ketika load dan simpan. Harus ada error/retry, bukan klaim berhasil; muat ulang sebelum coba lagi. Validasi ukuran/file type dan nomor telepon. Nama/nomor/alamat tetap terbaca setelah simpan.
6. Aktivitas: uji tiap tab kosong, ringkasan nol hanya jika data kosong, CTA kembali ke katalog/kost saya. Data nyata diuji setelah Arel menyediakan pengajuan. Ulang F01–F03 dan seluruh regresi yang relevan dari docs/finalization_acceptance.md.
7. Kamera profil pada HP, termasuk izin ditolak, gambar hilang saat Android mematikan proses, ukuran, web/Android/dua akun: gate sebelum APK final. Di web hanya galeri/file picker. Jika proses Android dihentikan ketika memilih foto, saat ini editor tidak memulihkan foto yang belum disimpan; uji dan tambahkan recovery bila dibutuhkan sebelum rilis produksi.
8. Setelah semua lulus: git diff --check, git status, stage hanya source paket, migration 004 dan asset. Commit lokal kedua; baru push branch dan PR setelah disetujui.

## Batas paket
Pola edit diuji terhadap baseline arsip, ZIP dan aset diperiksa. Flutter, PowerShell, PostgreSQL live tidak tersedia di lingkungan pembuatan paket; hasil 100 test lama bukan bukti patch baru lulus. Widget test tambahan mencakup kedua peran, validasi foto, aksi pilih foto, viewport kecil.
Bila upload selesai tapi koneksi hilang sebelum RPC terkonfirmasi, file upload bisa menjadi orphan; client tidak menghapusnya otomatis agar tidak merusak profil yang mungkin sudah tersimpan. Saat foto diganti/dihapus berhasil, client mencoba membersihkan versi lama. Sebelum produksi, buat kebijakan retensi untuk objek orphan dan mekanisme penghapusan akun; jangan menulis langsung ke storage.objects. Pembayaran manual dan pengajuan sewa dari Arel belum diuji end-to-end.
