# kasbon-be

Backend API untuk aplikasi Kasbon (pengingat hutang & piutang).  
Dibangun dengan [Hono](https://hono.dev/) + TypeScript, disiapkan untuk deploy di Vercel.

## Struktur folder

- `src/app.ts` — Instance Hono utama; mendaftarkan route `/health`, `/auth`, `/me`, `/sync`.
- `src/index.ts` — Entry point yang mengekspor `app` (kompatibel dengan setup Vercel/Hono).
- `src/routes/` — Definisi route per domain (`auth.ts`, `me.ts`, `sync.ts`).
- `src/services/` — Logika bisnis/service layer (`auth-service.ts`, `sync-service.ts`).
- `src/middleware/` — Middleware (auth, error handler).
- `src/db/` — Database layer.
  - `schema.ts` — Definisi skema; `synced_at` pada `debts`/`payments` presisi milidetik.
  - `client.ts` — Inisialisasi client DB (neon-http).
  - `migrations/` — File migrasi database; dijalankan oleh `npm run migrate`.
  - `cleanup.ts` — Retensi data lewat `npm run db:cleanup`.
- `src/validators/` — Validasi input/request.
- `src/utils/` — Helper/utilitas umum.
- `src/config/` — Konfigurasi aplikasi (env).
- `scripts/smoke-test.ts` — Uji integrasi tanpa server/port, lewat `app.request()`.
- `.env.example` — Contoh variabel environment yang dibutuhkan.

## Environment variables

Salin `.env.example` menjadi `.env` lalu isi nilainya:

- `DATABASE_URL` — Connection string database.
- `JWT_ACCESS_SECRET` — Secret untuk access token JWT (minimal 32 karakter).
- `JWT_REFRESH_SECRET` — Secret untuk refresh token JWT (minimal 32 karakter).
- `ADMIN_SECRET` — Secret untuk header `X-Admin-Secret` pada reset password (minimal 32 karakter).
- `INVITE_CODE` — Kode undangan registrasi (minimal 8 karakter).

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
| `JWT_ACCESS_SECRET` | minimal 32 karakter | Secret penandatangan access token |
| `JWT_REFRESH_SECRET` | minimal 32 karakter | Secret penandatangan refresh token |
| `ADMIN_SECRET` | minimal 32 karakter | Secret untuk header `X-Admin-Secret` |
| `INVITE_CODE` | minimal 8 karakter | Kode undangan registrasi |

Semua batas tersebut diverifikasi oleh `validateEnv()` saat modul dimuat. Nilai rahasia tidak disimpan di repo; `.env.example` hanya berisi nama variabel.

### Migrasi ke database produksi

Migrasi dijalankan manual, bukan otomatis saat deploy. Setel variabel **di sesi terminal saja** (jangan mengubah atau membuat `.env`), lalu jalankan migrasi dari folder `kasbon-be`:

```powershell
$env:DATABASE_URL = '<connection-string-produksi>'
$env:JWT_ACCESS_SECRET = '<secret produksi, minimal 32 karakter>'
$env:JWT_REFRESH_SECRET = '<secret produksi, minimal 32 karakter>'
$env:ADMIN_SECRET = '<secret produksi, minimal 32 karakter>'
$env:INVITE_CODE = '<kode produksi, minimal 8 karakter>'
npm run migrate
```

`DATABASE_URL` menentukan database target. Kelima variabel perlu diset di sesi yang sama karena `validateEnv()` memeriksa semuanya; hal ini juga berlaku bila sesi tersebut tidak memuat `.env`. Migrasi idempoten lewat tabel `schema_migrations`, jadi aman diulang.

### Memeriksa hasil deploy

```bash
curl https://<domain-vercel>/health
```

Respons sukses adalah `{"status":"ok"}` dengan HTTP 200. Karena `src/index.ts` memvalidasi env saat modul dimuat, status 200 juga menandakan kelima variabel terbaca; bila ada yang kurang atau terlalu pendek, request gagal sebelum handler `/health` berjalan.

## Batas, toleransi, dan retensi

- Rate limit per 15 menit, dihitung per email **dan** per IP: registrasi 10, login 5, admin reset 10. Login yang gagal ke-6 ditolak dengan kode `RATE_LIMITED`. IP dibaca dari `x-real-ip` (atau elemen terakhir `x-forwarded-for`).
- `/sync/push` menolak per baris bila `created_at` atau `updated_at` lebih dari **10 menit** di depan jam server, dengan alasan `timestamp_in_future`. Toleransi ini konstanta di `src/services/sync-service.ts` (`FUTURE_TOLERANCE_MS`).
- Alasan skip `/sync/push`: `not_newer` (`updated_at` lebih lama atau sama) dan `not_allowed` (pemilik tidak sesuai atau `debt_id` tidak ditemukan/milik user lain). Keduanya tidak membocorkan keberadaan catatan user lain.
- Kursor `/sync/pull` adalah base64 dari `{ synced_at, id, entity }`. `synced_at` di `debts`/`payments` disimpan presisi milidetik agar tidak ada baris terlewat/duplikat saat dibulatkan ke `Date` JavaScript. `entity` dipakai sebagai tie-breaker ketika dua baris memiliki `synced_at` dan `id` sama.
- Retensi dijalankan manual tanpa cron: `npm run db:cleanup` menghapus `login_attempts` lebih tua dari 24 jam dan `refresh_tokens` yang expired/revoked lebih dari 7 hari. Keluarannya hanya jumlah baris yang dihapus.

## Cek tipe dan unit test

```bash
npx tsc --noEmit
npm test              # hanya unit test; tidak menjalankan uji integrasi
```

## Uji integrasi

Uji integrasi memakai database dev yang sama seperti `npm run dev`, **tanpa** menyalakan server atau membuka port. Skrip memuat `.env` di dalam proses, memanggil `app.request()`, memakai email acak `uji.<acak>@example.com` dan `x-real-ip` berbeda per skenario, lalu menghapus hanya data uji yang dibuatnya.

```bash
npm run migrate
npm run test:integration
```

Keluaran skrip hanya `PASS`/`FAIL` per pemeriksaan. Token, password, dan isi environment tidak pernah dicetak. `npm run test:integration` sengaja **tidak** masuk ke `npm test`.

## Endpoint utama

- `GET /health` → `{ "status": "ok" }`
- `POST /auth/register`, `POST /auth/login`, `POST /auth/refresh`, `POST /auth/logout`, `POST /auth/admin-reset`
- `GET /me` — butuh `Authorization: Bearer <access_token>`
- `POST /sync/push`, `GET /sync/pull` — butuh access token; `pull` menerima `cursor` dan `limit` (1–500, default 200)
