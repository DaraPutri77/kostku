# Finalisasi KostKu — gate integrasi dan penerimaan
Tanggal persiapan: 31 Desember 2026. Baseline referensi: paket Modern Living dari checkpoint 9e6362c, bukan bukti bahwa semua PR Modern sudah merge. Jangan menghapus data lama atau mengulang migrasi 001/002. Instal pada branch terpisah dari main terbaru yang telah menggabungkan Modern Dara, Amel, dan Arel.

## Kontrak bisnis
- Permintaan sewa belum mengurangi inventaris. Persetujuan pemilik = reservasi 1 kamar + satu tagihan untuk periode 1–12 bulan. Harga disalin saat permintaan dan diverifikasi kembali saat persetujuan. Jika berubah, tolak permintaan lama agar penyewa mengajukan ulang.
- Tagihan total = harga bulanan x bulan; due date 3 hari kalender WIB setelah persetujuan. Lewat jatuh tempo tidak otomatis membatalkan: pemilik atau penyewa bisa membatalkan tagihan yang belum dilaporkan/dibayar. Tidak ada deposit, prorata, pengembalian dana, pembayaran berkala otomatis, atau perpanjangan di paket ini.
- Penyewa melaporkan pembayaran tunai/transfer manual, bukan transaksi bank melalui aplikasi. Pemilik wajib memeriksa dana sebenarnya sebelum menekan verifikasi; sistem tidak boleh mengklaim pembayaran sukses dari tombol penyewa. Jangan gunakan uang sungguhan, nomor kartu, OTP, PIN, kredensial, atau informasi rekening lengkap saat demo. Referensi transfer hanya kode referensi uji.
- Verifikasi mengaktifkan sewa mulai tanggal WIB saat diverifikasi. Pembayaran ditolak dapat dilaporkan ulang; setiap upaya tercatat. Kamar dilepas hanya ketika sewa dibatalkan sebelum lunas atau pemilik menyelesaikan setelah tanggal akhir.
- Akun pemilik dapat melihat pelanggan terkait pengajuan/sewa properti sendiri. Nama pelanggan merupakan snapshot ketika pengajuan dibuat. Profil pribadi (telepon dan alamat opsional) hanya dapat dibaca akun bersangkutan. Email dan role tidak dapat diedit melalui formulir.
- Chat teks 1:1 per properti dan pasangan pemilik–penyewa. Chat dapat dimulai dari detail katalog cloud. Pesan terakhir 100, refresh manual dan polling setiap 5 detik selama halaman chat dibuka; belum ada push notification, lampiran atau pagination riwayat. Aktivitas menampilkan sampai 200 baris terbaru per tabel; untuk UAS gunakan data uji kecil.
- Cloud booking, pembayaran, profil, dan chat harus online. Katalog/CRUD SQLite lama tetap bekerja sesuai kemampuan sebelumnya; perubahan stok server menaikkan revision sehingga draft lama tidak menimpa reservasi. Konflik sinkronisasi harus diselesaikan dengan data server, lalu edit ulang properti bila diperlukan.
- Penghapusan akun yang memiliki riwayat diblokir oleh foreign key; sebelum produksi/Play Store, desain alur hapus akun dan anonimisasi/retensi yang sesuai. Jangan melakukan penghapusan permanen dari SQL tanpa rencana.
- Penghapusan properti dengan reservasi atau sewa aktif ditolak oleh server. Unpublish diperbolehkan (riwayat tetap). Jika form offline memungkinkan perubahan tersebut secara lokal, itu belum merupakan keberhasilan server; periksa status sinkron sebelum demo.

## Prosedur migration SQL
1. Verifikasi baseline di Git. Backup database atau gunakan proyek Supabase pengujian dengan schema 001 dan 002 yang sama. Gunakan akun dan properti uji; jangan memasukkan data pribadi pengguna nyata.
2. Buka SQL Editor pada proyek yang benar. Jalankan query pra-verifikasi ini:
```sql
select to_regclass('public.kostku_profiles') as profiles,
       to_regclass('public.kostku_properties') as properties,
       to_regclass('public.kostku_rentals') as rentals;
```
Profiles dan properties harus ada; rentals harus null. Jika tidak cocok, berhenti. 
3. Buka isi file supabase/migrations/003_kostku_rental.sql dari branch Dara, jalankan sekali. File memakai BEGIN/COMMIT; jika error, berhenti dan kirim pesan error SQL (tanpa URL/kunci/password). Jangan jalankan ulang 001/002.
4. Jalankan query baca saja:
```sql
select tablename, rowsecurity from pg_tables
where schemaname='public' and tablename in (
  'kostku_tenant_details','kostku_rentals','kostku_invoices','kostku_payments',
  'kostku_chat_threads','kostku_chat_messages') order by tablename;
select proname, prosecdef from pg_proc join pg_namespace n on n.oid=pronamespace
where n.nspname='public' and proname in (
  'kostku_edit_tenant_profile','kostku_request_rental','kostku_change_rental',
  'kostku_submit_payment','kostku_review_payment','kostku_open_chat','kostku_send_chat');
```
Enam tabel RLS true, tujuh RPC SECURITY DEFINER. Ini pemeriksaan struktur, bukan pengujian otorisasi.

## Tahap integrasi PC/web (tidak boleh dilewati)
| ID | PIC | Skenario | Harapan | Bukti aktual |
|---|---|---|---|---|
| F01 | Dara | Logout -> Batal, kemudian Keluar | Batal tetap login; konfirmasi kembali ke login dan sesi ditutup | Belum diuji |
| F02 | Dara | Edit nama/telepon/alamat; logout login; akun lain | Data tersimpan, akun lain tidak bisa membaca informasi pribadi | Belum diuji |
| F03 | Dara | Login owner/tenant/admin dan guest | Owner/tenant Aktivitas, admin tetap menu admin, guest tidak punya aksi cloud | Belum diuji |
| F04 | Amel | GPS tanpa alamat; isi manual; kosongkan; isi lagi | Warning alamat muncul jika kosong, hilang otomatis bila valid; alamat lama tidak terhapus | Belum diuji |
| F05 | Amel | CRUD draft, publish, foto, lokasi/pin, offline -> online | Data benar dan status sinkron jujur, tidak ada duplikat | Belum diuji |
| F06 | Arel | Detail properti publik, ajukan 2 bulan; ketuk dua kali | Tepat 1 pengajuan terbuka, harga/durasi sesuai | Belum diuji |
| F07 | Amel+Arel | Dua tenant ajukan kamar terakhir; owner setujui keduanya | Hanya satu approval sukses; inventaris nol, satu invoice | Belum diuji |
| F08 | Arel | Owner setujui; tenant lihat tagihan | Total benar; belum lunas; sewa belum aktif | Belum diuji |
| F09 | Dara+Amel | Tenant lapor transfer manual; owner tolak; lapor ulang | Riwayat kedua upaya, tagihan masih belum lunas hingga diverifikasi | Belum diuji |
| F10 | Dara+Amel | Owner verifikasi dengan data uji | Tagihan lunas, satu sewa aktif, satu pembayaran verified, tanggal benar | Belum diuji |
| F11 | Amel | Pembatalan unpaid / reject; edit stok lama; hapus kost aktif | Reservasi dilepas satu kali, stok tidak negatif; tindakan berbahaya ditolak server | Belum diuji |
| F12 | Arel | Chat tenant -> owner -> tenant, tenant lain | Pesan dua arah; orang lain tidak dapat melihat thread atau mengirim | Belum diuji |
| F13 | Dara | Request RPC dengan ID milik akun lain, direct insert/update tanpa otorisasi | Ditolak server, tidak ada perubahan. Uji sebagai akun pengguna via client, bukan SQL Editor superuser | Belum diuji |
| F14 | Dara | Internet diputus saat write lalu kembali | Tidak ada klaim berhasil sebelum RPC; refresh memeriksa status; tidak ada duplikat sewa/invoice/pembayaran aktif | Belum diuji |
| F15 | Dara | Full Flutter suite setelah tiga merge; ulang regresi T12/T14, admin | Analyzer tanpa error/warning baru, seluruh tes lulus, UI dan server sesuai | Belum diuji |

## Tahap perangkat Android (setelah F01–F15 lulus)
Dara mengurus SDK/JDK, perangkat, signing/build; jangan upgrade dependency atau JDK sembarangan. Gunakan HP dengan USB debugging, periksa `flutter doctor -v` dan `flutter devices`, kemudian jalankan aplikasinya menggunakan Dart Define Supabase yang sama seperti sebelumnya (hanya publishable key). Jangan bagikan key rahasia. Uji:
- Instal / login / logout / tutup-buka aplikasi, layar kecil/besar dan keyboard.
- Camera capture + gallery, izin ditolak/diizinkan/diblokir, foto tersimpan setelah proses aplikasi berhenti.
- GPS aktif/nonaktif, izin lokasi denied/permanently denied, alamat manual, pilih titik peta, jarak garis lurus (bukan jarak perjalanan).
- Internet Wi-Fi/mobile, putus sambungan, refresh/sinkron, database tidak kehilangan data.
- Full end-to-end F06–F12 dengan dua akun dan perangkat/browser berbeda.
- Rekam log crash/analyzer dan perbaiki sampai tidak ada blocker. Catat perangkat, versi Android, build, hasil aktual, screenshot tanpa PII.
- Build APK uji, pasang dan ulang smoke test di HP. Build AAB release dan Play Store hanya sesudah semua gate lulus, cek persyaratan Play terbaru, signing, kebijakan privasi, hapus akun, Data safety, permission disclosure, test channel, review. Jangan unggah sebelum persetujuan tim.
- Video demo setelah sistem stabil: login penyewa, jelajah/detail, chat, sewa, pemilik menyetujui, tagihan, pembayaran manual dan verifikasi, profil, riwayat, lokasi/kamera nyata, logout. Data demo fiktif untuk skenario saja, bukan data pengguna real.

## Batas verifikasi pembuat paket
Pola perubahan diuji pada arsip Modern Living yang tersedia. Tidak tersedia Flutter/Dart, PowerShell, PostgreSQL atau akses proyek Supabase live di lingkungan pembuat, sehingga installer, build, migration dan test widget belum dieksekusi. Jangan menganggap hasil ini sudah release-ready. Gunakan log laptop dan bukti test untuk melanjutkan.
