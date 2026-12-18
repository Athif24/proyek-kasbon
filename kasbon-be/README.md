# kasbon-be

Backend API untuk aplikasi Kasbon (pengingat hutang & piutang).  
Dibangun dengan [Hono](https://hono.dev/) + TypeScript, disiapkan untuk deploy di Vercel.

## Struktur folder

- `src/app.ts` — Instance Hono utama. Mendaftarkan route (saat ini hanya `GET /health`).
- `src/index.ts` — Entry point yang mengekspor `app` (kompatibel dengan setup Vercel/Hono).
- `src/routes/` — Definisi route per domain.
  - `auth.ts` — Kerangka route autentikasi.
  - `debts.ts` — Kerangka route hutang/piutang.
  - `sync.ts` — Kerangka route sinkronisasi.
- `src/services/` — Logika bisnis/service layer.
- `src/middleware/` — Middleware (auth, error handler, dll).
- `src/db/` — Database layer.
  - `schema.ts` — Definisi skema.
  - `client.ts` — Inisialisasi client DB.
  - `migrations/` — File migrasi database.
- `src/validators/` — Validasi input/request.
- `src/utils/` — Helper/utilitas umum.
- `src/config/` — Konfigurasi aplikasi (env, konstanta).
- `.env.example` — Contoh variabel environment yang dibutuhkan.

## Environment variables

Salin `.env.example` menjadi `.env` lalu isi nilainya:

- `DATABASE_URL` — Connection string database.
- `JWT_ACCESS_SECRET` — Secret untuk access token JWT.
- `JWT_REFRESH_SECRET` — Secret untuk refresh token JWT.

## Menjalankan secara lokal

```bash
npm install
npm run dev
```

Atau dengan Vercel CLI:

```bash
npm install
vc dev
```

## Cek tipe

```bash
npx tsc --noEmit
```

## Endpoint saat ini

- `GET /health` → `{ "status": "ok" }`
