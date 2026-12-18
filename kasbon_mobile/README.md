# kasbon_mobile

Aplikasi Flutter (Android) untuk pengingat hutang & piutang (Kasbon).  
Saat ini berisi kerangka folder/struktur proyek saja (belum ada fitur).

## Struktur folder

- `lib/main.dart` — Entry point aplikasi. Berisi `MaterialApp` minimal yang bisa dijalankan.
- `lib/core/` — Fondasi/utilitas bersama aplikasi.
  - `lib/core/constants/` — Konstanta global (nama route, key, nilai tetap, dll).
  - `lib/core/utils/` — Helper/utilitas umum (format tanggal/uang, validator sederhana, dll).
  - `lib/core/services/` — Layanan aplikasi (akses API, notifikasi, storage, dll).
  - `lib/core/database/` — Setup database lokal (mis. SQLite/Drift/Isar) dan konfigurasi terkait.
  - `lib/core/theme/` — Tema aplikasi (warna, typography, tema Material).
- `lib/features/` — Modul per fitur. Tiap fitur punya subfolder:
  - `screens/` — Halaman/layar.
  - `widgets/` — Widget khusus fitur.
  - `providers/` — State management/provider untuk fitur.
  - `data/` — Sumber data fitur (model/DTO/repository lokal untuk fitur).
  Fitur yang disiapkan:
  - `lib/features/splash/` — Layar splash/awal.
  - `lib/features/auth/` — Autentikasi (login, register, lupa password).
  - `lib/features/home/` — Beranda.
  - `lib/features/debts/` — Hutang/piutang (daftar, tambah/edit, detail, pencarian, pilih kontak).
  - `lib/features/stats/` — Statistik/ringkasan.
  - `lib/features/notifications/` — Notifikasi/pengingat.
  - `lib/features/profile/` — Profil & pengaturan (template WA, backup/export).
- `lib/widgets/` — Komponen UI reusable lintas fitur.
- `lib/models/` — Model/domain object yang dipakai lintas fitur.
- `lib/routes/` — Definisi routing/navigasi.
- `assets/images/` — Aset gambar.
- `assets/icons/` — Aset ikon.
- `assets/fonts/` — Aset font.

## Menjalankan (dasar)

```bash
flutter pub get
flutter run
```
