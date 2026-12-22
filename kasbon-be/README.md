# kasbon-be

Backend API untuk aplikasi Kasbon (pengingat hutang & piutang).  
Dibangun dengan [Hono](https://hono.dev/) + TypeScript, disiapkan untuk deploy di Vercel. Autentikasi memakai **Firebase Authentication** (verifikasi ID token dengan JWKS Google via `jose`, tanpa service account).

## Struktur folder

- `src/app.ts` — Instance Hono utama; mendaftarkan route `/health`, `/auth`, `/me`, `/sync`.
- `src/index.ts` — Entry point yang mengekspor `app` (kompatibel dengan setup Vercel/Hono).
- `src/routes/` — Definisi route per domain (`auth.ts`, `me.ts`, `sync.ts`).
- `src/services/` — Logika bisnis/service layer (`claim-service.ts`, `sync-service.ts`).
- `src/middleware/` — Middleware (verifikasi & klaim auth, error handler).
- `src/db/` — Database layer.
  - `schema.ts` — Definisi skema; identitas akun = `users.firebase_uid`, `synced_at` pada `debts`/`payments` presisi milidetik.
  - `client.ts` — Inisialisasi client DB (neon-http).
  - `migrations/` — File migrasi database; dijalankan oleh `npm run migrate`.
  - `cleanup.ts` — Retensi data lewat `npm run db:cleanup`.
- `src/validators/` — Validasi input/request.
- `src/utils/` — Helper/utilitas umum (termasuk `firebase-token.ts`).
- `src/config/` — Konfigurasi aplikasi (env).
- `scripts/smoke-test.ts` — Uji integrasi tanpa server/port, lewat `app.request()`.
- `.env.example` — Contoh variabel environment yang dibutuhkan.

## Environment variables

Salin `.env.example` menjadi `.env` lalu isi nilainya:

- `DATABASE_URL` — Connection string database.
- `FIREBASE_PROJECT_ID` — Project ID Firebase; dipakai untuk `iss` dan `aud` verifikasi ID token.
- `INVITE_CODE` — Kode undangan klaim akun (minimal 16 karakter).

Untuk `npm run test:integration`, sesi terminal juga perlu `FIREBASE_WEB_API_KEY`, `TEST_A_EMAIL`, `TEST_A_PASSWORD`, `TEST_B_EMAIL`, `TEST_B_PASSWORD` (khusus skrip uji, tidak wajib di `validateEnv`).

## Menjalankan secara lokal

```bash
npm install
npm run migrate       # menerapkan file SQL baru secara idempoten
npm run dev
```

Atau dengan Vercel CLI:

```bash
npm install
vc dev
```

Migrasi memakai tabel `schema_migrations`, jadi aman dijalankan ulang.

## Deploy ke Vercel

- **Root Directory:** `kasbon-be`.
- **Framework Preset:** Hono terdeteksi otomatis dari `src/index.ts` yang mengekspor app sebagai _default export_. Build command dan output directory tidak perlu di-set, dan `vercel.json` tidak diperlukan.
- **Runtime:** Node.js 22.x (lihat `engines.node` di `package.json`).
- `src/dev.ts` dan `scripts/` tidak diimpor oleh `src/index.ts`, sehingga tidak ikut ter-bundle saat build.

Variabel lingkungan wajib (di Vercel: _Project → Settings → Environment Variables_):

| Variabel | Batas | Fungsi |
| --- | --- | --- |
| `DATABASE_URL` | wajib, tidak kosong | Connection string database produksi |
| `FIREBASE_PROJECT_ID` | wajib, tidak kosong | Project ID Firebase untuk verifikasi ID token |
| `INVITE_CODE` | minimal 16 karakter | Kode undangan klaim akun |

Semua batas tersebut diverifikasi oleh `validateEnv()` saat modul dimuat. Nilai rahasia tidak disimpan di repo; `.env.example` hanya berisi nama variabel.

### Migrasi ke database produksi

Migrasi dijalankan manual, bukan otomatis saat deploy. Setel variabel **di sesi terminal saja** (jangan mengubah atau membuat `.env`), lalu jalankan migrasi dari folder `kasbon-be`:

```powershell
$env:DATABASE_URL = '<connection-string-produksi>'
$env:FIREBASE_PROJECT_ID = '<project-id-firebase>'
$env:INVITE_CODE = '<kode produksi, minimal 16 karakter>'
npm run migrate
```

`DATABASE_URL` menentukan database target. Ketiga variabel perlu diset di sesi yang sama karena `validateEnv()` memeriksa semuanya; hal ini juga berlaku bila sesi tersebut tidak memuat `.env`. Migrasi idempoten per statement dan tercatat di `schema_migrations` setelah seluruh statement selesai. **Catatan:** `users` harus kosong sebelum `0002_firebase_auth.sql` dijalankan karena `firebase_uid` ditambahkan sebagai `NOT NULL` tanpa default.

### Memeriksa hasil deploy

```bash
curl https://<domain-vercel>/health
curl -i https://<domain-vercel>/me
```

- `GET /health` harus mengembalikan HTTP **200** dengan `{"status":"ok"}`. Karena `src/index.ts` memvalidasi env saat modul dimuat, status 200 juga menandakan ketiga variabel terbaca.
- `GET /me` tanpa token harus mengembalikan HTTP **401** dengan `error.code = MISSING_TOKEN`.

## Batas, toleransi, dan retensi

- Identitas akun adalah `firebase_uid` dari ID token Firebase (RS256, `iss=https://securetoken.google.com/<FIREBASE_PROJECT_ID>`, `aud=<FIREBASE_PROJECT_ID>`, `auth_time` tidak di masa depan, toleransi jam 60 detik untuk `iat`/`auth_time`). Token tidak ada/tidak valid → `401`; gagal mengambil kunci Google → `503 KEY_FETCH_FAILED`.
- `POST /auth/claim` membutuhkan ID token dan email dari token; tanpa email → `400 EMAIL_TIDAK_ADA`. Kode undangan benar → `200` (idempoten bila uid sudah klaim); salah → `403 KODE_UNDANGAN_SALAH`. Hanya kegagalan kode yang dihitung: **5 per `firebase_uid`** dan **10 per IP** per 15 menit → `429 RATE_LIMITED`. IP dibaca dari `x-real-ip` (atau elemen terakhir `x-forwarded-for`).
- `/me`, `/sync/push`, `/sync/pull` membutuhkan ID token dan akun yang sudah klaim; belum klaim → `403 BELUM_KLAIM`. Semua query memakai `users.id` hasil pemetaan `firebase_uid`, bukan input klien.
- `/sync/push` menolak per baris bila `created_at` atau `updated_at` lebih dari **10 menit** di depan jam server, dengan alasan `timestamp_in_future`. Toleransi ini konstanta di `src/services/sync-service.ts` (`FUTURE_TOLERANCE_MS`).
- Alasan skip `/sync/push`: `not_newer` (`updated_at` lebih lama atau sama) dan `not_allowed` (pemilik tidak sesuai atau `debt_id` tidak ditemukan/milik user lain). Keduanya tidak membocorkan keberadaan catatan user lain.
- Kursor `/sync/pull` adalah base64 dari `{ synced_at, id, entity }`. `synced_at` di `debts`/`payments` disimpan presisi milidetik agar tidak ada baris terlewat/duplikat saat dibulatkan ke `Date` JavaScript. `entity` dipakai sebagai tie-breaker ketika dua baris memiliki `synced_at` dan `id` sama.
- Retensi dijalankan manual tanpa cron: `npm run db:cleanup` menghapus `claim_attempts` lebih tua dari 24 jam. Keluarannya hanya jumlah baris yang dihapus.

## Cek tipe dan unit test

```bash
npx tsc --noEmit
npm test              # hanya unit test; tidak menjalankan uji integrasi
```

## Uji integrasi

Uji integrasi memakai database dev yang sama seperti `npm run dev`, **tanpa** menyalakan server atau membuka port. Skrip memuat `.env` di dalam proses, mendapatkan ID token Firebase asli lewat REST `accounts:signInWithPassword` (variabel uji di sesi terminal), memanggil `app.request()`, memakai `x-real-ip` berbeda per skenario, lalu menghapus hanya baris milik uid uji di awal dan akhir skrip (akun Firebase tidak dihapus).

```powershell
$env:FIREBASE_WEB_API_KEY = '<web api key>'
$env:TEST_A_EMAIL = '<email uji A>'
$env:TEST_A_PASSWORD = '<password uji A>'
$env:TEST_B_EMAIL = '<email uji B>'
$env:TEST_B_PASSWORD = '<password uji B>'
npm run migrate
npm run test:integration
```

Keluaran skrip hanya `PASS`/`FAIL` per pemeriksaan. Token, password, dan isi environment tidak pernah dicetak. `npm run test:integration` sengaja **tidak** masuk ke `npm test`.

## Endpoint utama

- `GET /health` → `{ "status": "ok" }`
- `POST /auth/claim` — butuh `Authorization: Bearer <firebase_id_token>`; body `{ invite_code, nama, nomor_wa? }`
- `GET /me` — butuh ID token + sudah klaim
- `POST /sync/push`, `GET /sync/pull` — butuh ID token + sudah klaim; `pull` menerima `cursor` dan `limit` (1–500, default 200)
