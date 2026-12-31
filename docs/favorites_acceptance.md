# Finalisasi Dara: menu Favorit terintegrasi

## Ruang lingkup
- Penyewa online: empat menu Jelajah, Favorit, Aktivitas, Profil (desktop dan HP). Pemilik/admin tetap dengan navigasi perannya.
- Kartu, detail dan halaman Favorit memakai satu FavoriteStore dan loader katalog. Filter Jelajah tidak mengubah daftar Favorit. Kost penuh tetap bisa disimpan dan dilihat.
- Simpan/hapus baru ditampilkan berhasil setelah server mengonfirmasi. Jika koneksi gagal, tampilkan error dan Coba lagi; data sebelumnya tetap dipertahankan sampai baca ulang.
- Favorit akun online tersimpan di Supabase. Sinkron setelah membuka Favorit, muat ulang, kembali aktif atau polling katalog (30 detik); bukan realtime instan. Di mode lokal, data tetap hanya di perangkat sendiri.
- Daftar favorit lama dari browser/perangkat pertama diimpor sekali per akun saat pertama membaca favorit dengan migrasi baru. Hanya ID properti yang masih dipublikasikan diimpor. Jika lebih dari satu perangkat memiliki daftar lama, daftar dari perangkat lain tidak otomatis digabung; mencegah favorit yang sudah dihapus hidup kembali. Mulai dari browser lama sebelum memulai aplikasi di HP. Favorit yang kemudian disembunyikan pemilik tidak tampil sebagai properti publik, dan jumlahnya diberi keterangan; tidak dihapus otomatis.
- Belum termasuk pengajuan sewa dan chat dari detail (paket Arel tetap kompatibel). Tidak mengubah skema autentikasi, foto profil, tagihan, transaksi atau lifecycle sewa.

## Instalasi sebelum commit
Hentikan Flutter. Installer menerima perubahan belum di-commit dari paket polish, namun menolak staged file dan perubahan lain. Backup source yang diubah disimpan ke Temp. Tidak mengubah SQL live.
```powershell
cd "$env:USERPROFILE\kostku"
git status --short --branch
Expand-Archive -LiteralPath "$env:USERPROFILE\Downloads\KostKu-Dara-Favorites.zip" -DestinationPath "$env:USERPROFILE\Downloads" -Force
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\Downloads\KostKu-Dara-Favorites\Install-KostKuFavorites.ps1" -ProjectRoot (Get-Location).Path
```
Jika baseline berbeda, kirim log. Jangan reset atau overwrite manual. Target 108 tes jika baseline 105 sebelumnya tidak berubah.

## Database setelah analyze/test lulus
Gunakan proyek demo yang sama, dengan backup. Jangan menjalankan ulang migrasi lama. Pastikan `select to_regclass('public.kostku_favorites');` masih NULL. Simulasi 005 dengan rollback:
```powershell
$sql = Get-Content -LiteralPath ".\supabase\migrations\005_kostku_favorites.sql" -Raw
if ($sql -notmatch '(?i)commit;\s*$') { throw "Periksa akhir file SQL." }
Set-Clipboard -Value ($sql -replace '(?i)commit;\s*$', 'rollback;')
```
Paste ke query baru dan Run. Jika sukses, jalankan file asli (baris akhir commit):
```powershell
Set-Clipboard -Value (Get-Content -LiteralPath ".\supabase\migrations\005_kostku_favorites.sql" -Raw)
```
Verifikasi konfigurasi:
```sql
select tablename, rowsecurity from pg_tables
where schemaname='public' and tablename='kostku_favorites';
select p.proname, p.prosecdef,
has_function_privilege('authenticated',p.oid,'EXECUTE') as authenticated_access,
has_function_privilege('anon',p.oid,'EXECUTE') as anonymous_access
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in ('kostku_load_favorites','kostku_set_favorite');
select policyname, cmd from pg_policies
where schemaname='public' and tablename='kostku_favorites';
```
Target: RLS true, kedua RPC true/true/false, satu SELECT policy. Tidak membuka data milik akun lain.

## Gates uji manual
- Login penyewa lama di browser lama: favorit yang masih dipublikasikan tetap ada. Tambah dua favorit melalui kartu dan detail. Hati konsisten di tiga tampilan. Buat filter pencarian Jelajah yang tidak cocok dengan favorit; menu Favorit tetap menunjukkan kedua properti.
- Hapus salah satu dari detail, kembali ke menu Favorit, jumlah dan tampilan kartu berubah. Hapus terakhir: tampilan kosong dan tombol Jelajah kost. Tambah lagi. Uji kost penuh (jika ada) tetap terlihat sebagai penuh.
- Refresh dan keluar/masuk kembali; buka akun di browser incognito lain untuk memastikan daftar sama. Hapus di browser kedua, muat ulang browser pertama dan pastikan tidak muncul kembali (uji migrasi lama).
- Akun penyewa kedua tidak melihat favorit akun pertama. Akun pemilik tidak memiliki tab Favorit. Uji akses RLS/RPC menggunakan akun nyata: penyewa hanya dapat membaca milik sendiri, RPC tidak menerima user_id target, pemilik/anon tidak dapat memodifikasi.
- Putus koneksi ketika simpan, pastikan tidak ada sukses palsu. Sambung kembali dan muat ulang. Jika respons server hilang setelah commit, data final dikonfirmasi melalui muat ulang.
- Uji navigasi desktop/viewport 320 dan 390. Aktivitas, profil, pemilik tetap seperti sebelumnya. Ulang alur detail/rental/chat setelah Arel merge.
- Jalankan semua gates finalization_acceptance.md dan profile_polish_acceptance.md sebelum release.

Tes tambahan mencakup baca ulang dari repository yang sama, kegagalan penyimpanan, dan alur filter/halaman Favorit/detail menggunakan repository uji. SQL dan runtime Flutter belum dijalankan di lingkungan pembuat paket.
