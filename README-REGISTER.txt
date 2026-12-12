KOSTKU - IMPLEMENTASI MODUL REGISTER

Isi paket:
1. lib/modules/auth/register/register_controller.dart (baru)
2. lib/modules/auth/register/register_binding.dart (baru)
3. lib/modules/auth/register/register_view.dart (baru)
4. lib/app/routes/app_pages.dart (diperbarui untuk route Register)
5. lib/modules/auth/login/login_controller.dart (link Daftar sekarang diarahkan ke Register)
6. test/register_widget_test.dart (pengujian baru)

PENTING:
- lib/modules/auth/login/login_view.dart TIDAK diubah.
- lib/modules/auth/login/login_controller.dart hanya diubah pada navigasi Register.
- AppRoutes.register yang sudah ada dipakai kembali.
- Register saat ini menangani UI, validasi, dan simulasi validasi form.
- Belum ada penyimpanan akun ke database karena backend/API belum diintegrasikan.

CARA MEMASANG:
1. Ekstrak ZIP ini ke folder utama project kostku.
2. Izinkan Windows/VS Code menimpa file yang memang diperbarui.
3. Jalankan:

   dart format lib/modules/auth/register lib/app/routes/app_pages.dart lib/modules/auth/login/login_controller.dart test/register_widget_test.dart
   flutter analyze
   flutter test

4. Jalankan aplikasi:

   flutter run -d chrome

5. Periksa tampilan Register melalui tombol "Daftar sekarang" di Login.

JANGAN commit atau push sebelum flutter analyze dan flutter test berhasil.
Jika semua berhasil, jalankan:

   git status
   git add lib/app/routes/app_pages.dart lib/modules/auth/login/login_controller.dart lib/modules/auth/register test/register_widget_test.dart
   git commit -m "Add KostKu registration screen"
   git push origin feature/auth-register
