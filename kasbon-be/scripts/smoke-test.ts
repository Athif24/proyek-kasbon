import 'dotenv/config'

import { randomUUID } from 'node:crypto'
import { inArray } from 'drizzle-orm'

import { app } from '../src/app.js'
import { getEnv } from '../src/config/env.js'
import { getDb } from '../src/db/client.js'
import { debts, login_attempts, payments, refresh_tokens, users } from '../src/db/schema.js'

type Json = Record<string, any>

const env = getEnv()
const suffix = `${Date.now().toString(36)}${randomUUID().slice(0, 6)}`
const email = (label: string) => `uji.${label}${suffix}@example.com`

let ipSequence = 0
const newIp = (): string => {
  ipSequence += 1
  return `10.${(ipSequence % 200) + 10}.${(Math.floor(ipSequence / 200) % 200) + 10}.${10 + Math.floor(Math.random() * 200)}`
}

const userIds = new Set<string>()
const emails = new Set<string>()
const ips = new Set<string>()

let pass = 0
let fail = 0

function check(name: string, ok: boolean): void {
  if (ok) {
    pass += 1
    console.log(`PASS  ${name}`)
  } else {
    fail += 1
    console.log(`FAIL  ${name}`)
  }
}

const errorCode = (body: Json): string | undefined =>
  body.error && typeof body.error === 'object'
    ? ((body.error as Json).code as string | undefined)
    : undefined

const reasons = (body: Json, key: 'rejected' | 'skipped'): string[] =>
  Array.isArray(body[key])
    ? (body[key] as Json[]).map((row) => String(row.reason))
    : []

interface RequestOptions {
  method?: string
  token?: string
  ip?: string
  adminSecret?: string
  body?: unknown
}

async function request(
  path: string,
  options: RequestOptions = {},
): Promise<{ status: number; body: Json }> {
  const requestIp = options.ip ?? newIp()
  ips.add(requestIp)
  const headers: Record<string, string> = { 'x-real-ip': requestIp }

  if (options.body !== undefined) {
    headers['content-type'] = 'application/json'
    if (typeof options.body === 'object' && options.body !== null) {
      const record = options.body as Json
      if (typeof record.email === 'string') emails.add(record.email)
    }
  }
  if (options.token) headers.authorization = `Bearer ${options.token}`
  if (options.adminSecret) headers['x-admin-secret'] = options.adminSecret

  const response = await app.request(path, {
    method: options.method ?? 'GET',
    headers,
    body: options.body === undefined ? undefined : JSON.stringify(options.body),
  })
  return { status: response.status, body: (await response.json()) as Json }
}

const PAST = '2026-01-01T00:00:00.000Z'
const OLDER = '2025-12-31T00:00:00.000Z'
const NEWER = '2026-01-02T00:00:00.000Z'

const debtPayload = (id: string, updatedAt = PAST, extra: Json = {}): Json => ({
  id,
  arah: 'piutang',
  nama: 'Data uji',
  nominal_total: 1000,
  tanggal_pinjam: '2026-01-01',
  jatuh_tempo: '2026-01-05',
  pengingat_h3: true,
  pengingat_h1: true,
  pengingat_h0: true,
  created_at: PAST,
  updated_at: updatedAt,
  ...extra,
})

const paymentPayload = (
  id: string,
  debtId: string,
  updatedAt = PAST,
  extra: Json = {},
): Json => ({
  id,
  debt_id: debtId,
  nominal: 500,
  tanggal: '2026-01-02',
  created_at: PAST,
  updated_at: updatedAt,
  ...extra,
})

try {
  const password = 'sandi-uji-12345'

  // 1. Register
  let res = await request('/auth/register', {
    method: 'POST',
    body: {
      nama: 'Uji',
      email: email('invite-salah'),
      password,
      invite_code: `${env.INVITE_CODE}-salah`,
    },
  })
  check('register invite salah ditolak', res.status === 401 && errorCode(res.body) === 'INVALID_INVITE')

  const emailA = email('user-a')
  res = await request('/auth/register', {
    method: 'POST',
    body: { nama: 'Uji A', email: emailA, password, invite_code: env.INVITE_CODE },
  })
  const userIdA = String(res.body.user?.id ?? '')
  userIds.add(userIdA)
  const accessA = String(res.body.access_token ?? '')
  const refreshA = String(res.body.refresh_token ?? '')
  check('register invite benar berhasil', res.status === 201 && accessA.length > 0)

  res = await request('/auth/register', {
    method: 'POST',
    body: { nama: 'Uji', email: emailA, password, invite_code: env.INVITE_CODE },
  })
  check('register email ganda ditolak', res.status === 400 && errorCode(res.body) === 'EMAIL_EXISTS')

  res = await request('/auth/register', {
    method: 'POST',
    body: {
      nama: 'Uji',
      email: email('pendek'),
      password: 'pendek',
      invite_code: env.INVITE_CODE,
    },
  })
  check(
    'register password pendek ditolak',
    res.status === 400 && errorCode(res.body) === 'VALIDATION_ERROR',
  )

  const emailB = email('user-b')
  res = await request('/auth/register', {
    method: 'POST',
    body: { nama: 'Uji B', email: emailB, password, invite_code: env.INVITE_CODE },
  })
  const userIdB = String(res.body.user?.id ?? '')
  userIds.add(userIdB)
  const accessB = String(res.body.access_token ?? '')
  check('register user B berhasil', res.status === 201 && accessB.length > 0)

  const emailC = email('user-c')
  res = await request('/auth/register', {
    method: 'POST',
    body: { nama: 'Uji C', email: emailC, password, invite_code: env.INVITE_CODE },
  })
  const userIdC = String(res.body.user?.id ?? '')
  userIds.add(userIdC)
  const accessC = String(res.body.access_token ?? '')
  check('register user C berhasil', res.status === 201 && accessC.length > 0)

  // 2. Login dan /me
  res = await request('/auth/login', {
    method: 'POST',
    body: { email: emailA, password: `${password}-salah` },
  })
  check(
    'login salah ditolak',
    res.status === 401 && errorCode(res.body) === 'INVALID_CREDENTIALS',
  )

  res = await request('/auth/login', {
    method: 'POST',
    body: { email: emailA, password },
  })
  const accessLoginA = String(res.body.access_token ?? '')
  const refreshLoginA = String(res.body.refresh_token ?? '')
  check('login benar berhasil', res.status === 200 && accessLoginA.length > 0)

  res = await request('/me')
  check('/me tanpa token ditolak', res.status === 401 && errorCode(res.body) === 'MISSING_TOKEN')

  res = await request('/me', { token: accessLoginA })
  check(
    '/me dengan token sukses tanpa password_hash',
    res.status === 200 &&
      res.body.email === emailA &&
      !JSON.stringify(res.body).includes('password_hash'),
  )

  // 3. Rotasi refresh
  const first = await request('/auth/refresh', {
    method: 'POST',
    body: { refresh_token: refreshLoginA },
  })
  const firstToken = String(first.body.refresh_token ?? '')
  check(
    'refresh pertama sukses',
    first.status === 200 && firstToken.length > 0 && firstToken !== refreshLoginA,
  )

  const second = await request('/auth/refresh', {
    method: 'POST',
    body: { refresh_token: refreshLoginA },
  })
  const secondToken = String(second.body.refresh_token ?? '')
  check(
    'refresh retry sekali sukses',
    second.status === 200 && secondToken.length > 0 && secondToken !== firstToken,
  )

  const third = await request('/auth/refresh', {
    method: 'POST',
    body: { refresh_token: refreshLoginA },
  })
  check('refresh ketiga ditolak', third.status === 401 && errorCode(third.body) === 'REFRESH_REUSED')

  const revoked = await request('/auth/refresh', {
    method: 'POST',
    body: { refresh_token: secondToken },
  })
  check(
    'family dicabut termasuk token terbaru',
    revoked.status === 401 && errorCode(revoked.body) === 'INVALID_REFRESH',
  )

  // 4. Push
  const debtId1 = randomUUID()
  const paymentId1 = randomUUID()
  const initialDebt = debtPayload(debtId1)
  const initialPayment = paymentPayload(paymentId1, debtId1)

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { debts: [initialDebt], payments: [initialPayment] },
  })
  check(
    'push baru diterima',
    Boolean(res.body.accepted?.debts?.includes(debtId1)) &&
      Boolean(res.body.accepted?.payments?.includes(paymentId1)),
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { debts: [initialDebt], payments: [initialPayment] },
  })
  check('push updated_at sama ditolak not_newer', reasons(res.body, 'skipped').includes('not_newer'))

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: {
      debts: [debtPayload(debtId1, OLDER, { created_at: OLDER })],
      payments: [paymentPayload(paymentId1, debtId1, OLDER, { created_at: OLDER })],
    },
  })
  check('push lebih lama ditolak not_newer', reasons(res.body, 'skipped').includes('not_newer'))

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { debts: [debtPayload(debtId1, NEWER, { created_at: NEWER })] },
  })
  check('push lebih baru diterima', Boolean(res.body.accepted?.debts?.includes(debtId1)))

  const paymentId2 = randomUUID()
  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { payments: [paymentPayload(paymentId2, debtId1)] },
  })
  check(
    'payment ke catatan sendiri diterima',
    Boolean(res.body.accepted?.payments?.includes(paymentId2)),
  )

  const debtIdB = randomUUID()
  res = await request('/sync/push', {
    method: 'POST',
    token: accessB,
    body: { debts: [debtPayload(debtIdB)] },
  })
  check('user B push catatan sendiri diterima', Boolean(res.body.accepted?.debts?.includes(debtIdB)))

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { payments: [paymentPayload(randomUUID(), debtIdB)] },
  })
  check(
    'payment ke catatan user lain ditolak not_allowed',
    reasons(res.body, 'skipped').includes('not_allowed'),
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { payments: [paymentPayload(randomUUID(), randomUUID())] },
  })
  check(
    'payment ke debt tidak ada ditolak not_allowed',
    reasons(res.body, 'skipped').includes('not_allowed'),
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { debts: [debtPayload(randomUUID(), PAST, { arah: 'salah' })] },
  })
  check('arah invalid ditolak', reasons(res.body, 'rejected').includes('invalid_payload'))

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { payments: [paymentPayload(randomUUID(), debtId1, PAST, { nominal: -1 })] },
  })
  check('nominal negatif ditolak', reasons(res.body, 'rejected').includes('invalid_payload'))

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { debts: [debtPayload(randomUUID(), PAST, { tanggal_pinjam: '2026-02-31' })] },
  })
  check('tanggal 31 Februari ditolak', reasons(res.body, 'rejected').includes('invalid_payload'))

  const future = new Date(Date.now() + 11 * 60 * 1000).toISOString()
  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { debts: [debtPayload(randomUUID(), future)] },
  })
  check(
    'updated_at di depan ditolak timestamp_in_future',
    reasons(res.body, 'rejected').includes('timestamp_in_future'),
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: accessLoginA,
    body: { debts: [debtPayload(randomUUID(), PAST, { created_at: future })] },
  })
  check(
    'created_at di depan ditolak timestamp_in_future',
    reasons(res.body, 'rejected').includes('timestamp_in_future'),
  )

  // 5. Pull dengan enam baris bersynced_at sama
  const pullTime = new Date(Math.floor(Date.now() / 1000) * 1000)
  const pullDebtIds = Array.from({ length: 3 }, () => randomUUID())
  const pullPaymentIds = Array.from({ length: 3 }, () => randomUUID())
  await getDb().insert(debts).values(
    pullDebtIds.map((id) => ({
      id,
      user_id: userIdC,
      arah: 'piutang',
      nama: 'Uji pull',
      nominal_total: 1000,
      tanggal_pinjam: '2026-01-01',
      jatuh_tempo: '2026-01-05',
      pengingat_h3: true,
      pengingat_h1: true,
      pengingat_h0: true,
      created_at: pullTime,
      updated_at: pullTime,
      synced_at: pullTime,
    })),
  )
  await getDb().insert(payments).values(
    pullPaymentIds.map((id, index) => ({
      id,
      user_id: userIdC,
      debt_id: pullDebtIds[index]!,
      nominal: 500,
      tanggal: '2026-01-02',
      created_at: pullTime,
      updated_at: pullTime,
      synced_at: pullTime,
    })),
  )

  const expected = new Set([...pullDebtIds, ...pullPaymentIds])
  const seen = new Set<string>()
  const pageSizes: number[] = []
  let cursor: string | undefined
  let hasMore = true
  let rounds = 0
  let lastStatus = 0

  while (hasMore && rounds < 10) {
    const query = cursor ? `?limit=2&cursor=${encodeURIComponent(cursor)}` : '?limit=2'
    res = await request(`/sync/pull${query}`, { token: accessC })
    lastStatus = res.status
    const rows = [
      ...((res.body.debts as Json[] | undefined) ?? []),
      ...((res.body.payments as Json[] | undefined) ?? []),
    ]
    pageSizes.push(rows.length)
    for (const row of rows) seen.add(String(row.id))
    hasMore = Boolean(res.body.has_more)
    cursor = res.body.next_cursor as string | undefined
    rounds += 1
  }

  check(
    'pull limit=2 mengambil 6 baris tanpa duplikat dan selesai',
    lastStatus === 200 &&
      seen.size === 6 &&
      [...expected].every((id) => seen.has(id)) &&
      rounds === 3,
  )
  check('setiap halaman pull berisi 2 baris', pageSizes.every((size) => size === 2))

  // 6. Isolasi antar pengguna
  res = await request('/sync/pull?limit=500', { token: accessB })
  const debtsB = (res.body.debts as Json[] | undefined) ?? []
  check(
    'isolasi dua pengguna',
    res.status === 200 &&
      debtsB.some((row) => row.id === debtIdB) &&
      debtsB.every((row) => row.id !== debtId1),
  )

  // 7. Admin reset
  res = await request('/auth/admin-reset', { method: 'POST', body: { email: emailA } })
  check(
    'admin reset tanpa header ditolak',
    res.status === 401 && errorCode(res.body) === 'INVALID_ADMIN_SECRET',
  )

  res = await request('/auth/admin-reset', {
    method: 'POST',
    body: { email: emailA },
    adminSecret: 'salah',
  })
  check(
    'admin reset secret salah ditolak',
    res.status === 401 && errorCode(res.body) === 'INVALID_ADMIN_SECRET',
  )

  res = await request('/auth/admin-reset', {
    method: 'POST',
    body: { email: emailA },
    adminSecret: env.ADMIN_SECRET,
  })
  const temporaryPassword = String(res.body.temporary_password ?? '')
  check('admin reset secret benar berhasil', res.status === 200 && temporaryPassword.length > 0)

  res = await request('/auth/login', {
    method: 'POST',
    body: { email: emailA, password },
  })
  check(
    'password lama gagal setelah reset',
    res.status === 401 && errorCode(res.body) === 'INVALID_CREDENTIALS',
  )

  res = await request('/auth/refresh', { method: 'POST', body: { refresh_token: refreshA } })
  check(
    'refresh lama dicabut setelah reset',
    res.status === 401 && errorCode(res.body) === 'INVALID_REFRESH',
  )

  res = await request('/auth/login', {
    method: 'POST',
    body: { email: emailA, password: temporaryPassword },
  })
  check('login password sementara sukses', res.status === 200 && typeof res.body.access_token === 'string')

  // 8. Logout lalu refresh ditolak
  res = await request('/auth/login', {
    method: 'POST',
    body: { email: emailB, password },
  })
  const refreshB = String(res.body.refresh_token ?? '')
  check('login user B untuk logout sukses', res.status === 200 && refreshB.length > 0)

  res = await request('/auth/logout', { method: 'POST', body: { refresh_token: refreshB } })
  check('logout sukses', res.status === 200)

  res = await request('/auth/refresh', { method: 'POST', body: { refresh_token: refreshB } })
  check(
    'refresh setelah logout ditolak',
    res.status === 401 && errorCode(res.body) === 'INVALID_REFRESH',
  )

  // 9. Rate limit login
  const emailRate = email('rate')
  const rateIp = newIp()
  let firstFiveValid = true
  for (let attempt = 0; attempt < 5; attempt += 1) {
    res = await request('/auth/login', {
      method: 'POST',
      ip: rateIp,
      body: { email: emailRate, password: `${password}-salah` },
    })
    if (res.status !== 401 || errorCode(res.body) !== 'INVALID_CREDENTIALS') {
      firstFiveValid = false
    }
  }
  check('lima login gagal masih INVALID_CREDENTIALS', firstFiveValid)

  res = await request('/auth/login', {
    method: 'POST',
    ip: rateIp,
    body: { email: emailRate, password: `${password}-salah` },
  })
  check(
    'login ke-6 kena RATE_LIMITED',
    res.status === 429 && errorCode(res.body) === 'RATE_LIMITED',
  )
} finally {
  try {
    const db = getDb()
    const ids = [...userIds]
    if (ids.length > 0) {
      await db.delete(payments).where(inArray(payments.user_id, ids))
      await db.delete(debts).where(inArray(debts.user_id, ids))
      await db.delete(refresh_tokens).where(inArray(refresh_tokens.user_id, ids))
    }
    const testEmails = [...emails]
    if (testEmails.length > 0) {
      await db.delete(login_attempts).where(inArray(login_attempts.email, testEmails))
    }
    const testIps = [...ips]
    if (testIps.length > 0) {
      await db.delete(login_attempts).where(inArray(login_attempts.ip, testIps))
    }
    if (ids.length > 0) {
      await db.delete(users).where(inArray(users.id, ids))
    }
    check('cleanup data uji', true)
  } catch {
    check('cleanup data uji', false)
  }
}

process.exitCode = fail > 0 ? 1 : 0
