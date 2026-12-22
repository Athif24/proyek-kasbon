import 'dotenv/config'

import { randomUUID } from 'node:crypto'
import { inArray, or } from 'drizzle-orm'

import { app } from '../src/app.js'
import { getEnv } from '../src/config/env.js'
import { getDb } from '../src/db/client.js'
import { claim_attempts, debts, payments, users } from '../src/db/schema.js'
import { newId } from '../src/utils/token.js'

type Json = Record<string, any>

const env = getEnv()
const suffix = `${Date.now().toString(36)}${randomUUID().slice(0, 6)}`

const webApiKey = process.env.FIREBASE_WEB_API_KEY ?? ''
const testAccounts = [
  { label: 'A', email: process.env.TEST_A_EMAIL ?? '', password: process.env.TEST_A_PASSWORD ?? '' },
  { label: 'B', email: process.env.TEST_B_EMAIL ?? '', password: process.env.TEST_B_PASSWORD ?? '' },
]

let ipSequence = 0
const newIp = (): string => {
  ipSequence += 1
  return `10.${(ipSequence % 200) + 10}.${(Math.floor(ipSequence / 200) % 200) + 10}.${10 + Math.floor(Math.random() * 200)}`
}

const userIds = new Set<string>()
const firebaseUids = new Set<string>()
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
  body?: unknown
}

async function request(
  path: string,
  options: RequestOptions = {},
): Promise<{ status: number; body: Json }> {
  const requestIp = options.ip ?? newIp()
  ips.add(requestIp)
  const headers: Record<string, string> = { 'x-real-ip': requestIp }
  if (options.body !== undefined) headers['content-type'] = 'application/json'
  if (options.token) headers.authorization = `Bearer ${options.token}`

  const response = await app.request(path, {
    method: options.method ?? 'GET',
    headers,
    body: options.body === undefined ? undefined : JSON.stringify(options.body),
  })
  return { status: response.status, body: (await response.json()) as Json }
}

/** ID token asli dari Firebase Auth REST; nilai sensitif tidak pernah dicetak. */
async function signIn(email: string, password: string): Promise<{ idToken: string; localId: string }> {
  if (!webApiKey || !email || !password) {
    throw new Error('Isi FIREBASE_WEB_API_KEY, TEST_A_EMAIL/PASSWORD, TEST_B_EMAIL/PASSWORD di sesi terminal')
  }
  const response = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${encodeURIComponent(webApiKey)}`,
    {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    },
  )
  const body = (await response.json()) as Json
  if (!response.ok || typeof body.idToken !== 'string' || typeof body.localId !== 'string') {
    throw new Error(`Gagal mendapatkan ID token Firebase untuk akun uji ${email}`)
  }
  return { idToken: body.idToken, localId: body.localId }
}

const PAST = '2026-01-01T00:00:00.000Z'
const OLDER = '2025-12-31T00:00:00.000Z'
const NEWER = '2026-01-02T00:00:00.000Z'
const MUCH_NEWER = '2026-01-03T00:00:00.000Z'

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

async function cleanupScope(): Promise<void> {
  const db = getDb()
  const ids = [...userIds]
  const uids = [...firebaseUids]
  const testIps = [...ips]

  if (ids.length > 0) {
    await db.delete(payments).where(inArray(payments.user_id, ids))
    await db.delete(debts).where(inArray(debts.user_id, ids))
  }
  const attemptFilter = or(
    uids.length > 0 ? inArray(claim_attempts.firebase_uid, uids) : undefined,
    testIps.length > 0 ? inArray(claim_attempts.ip, testIps) : undefined,
  )
  if (attemptFilter) await db.delete(claim_attempts).where(attemptFilter)
  if (ids.length > 0) await db.delete(users).where(inArray(users.id, ids))
}

try {
  // 0. Bersihkan sisa uji sebelumnya hanya untuk uid akun uji.
  const signedIn = []
  for (const account of testAccounts) {
    const signed = await signIn(account.email, account.password)
    signedIn.push({ ...account, ...signed })
    firebaseUids.add(signed.localId)
  }
  const [a, b] = signedIn as [
    { label: string; email: string; idToken: string; localId: string },
    { label: string; email: string; idToken: string; localId: string },
  ]
  const existingUsers = await getDb()
    .select({ id: users.id })
    .from(users)
    .where(inArray(users.firebase_uid, [...firebaseUids]))
  for (const row of existingUsers) userIds.add(row.id)
  await cleanupScope()

  const tokenA = a.idToken
  const tokenB = b.idToken
  const claimBody = (nama: string) => ({
    invite_code: env.INVITE_CODE,
    nama,
    nomor_wa: '08123456789',
  })

  // 1. Health & auth dasar
  let res = await request('/health')
  check('health 200', res.status === 200)

  res = await request('/me')
  check('/me tanpa token ditolak', res.status === 401 && errorCode(res.body) === 'MISSING_TOKEN')

  res = await request('/auth/claim', { method: 'POST', body: claimBody('Uji') })
  check('/auth/claim tanpa token ditolak', res.status === 401 && errorCode(res.body) === 'MISSING_TOKEN')

  res = await request('/me', { token: tokenA })
  check('/me sebelum klaim ditolak', res.status === 403 && errorCode(res.body) === 'BELUM_KLAIM')

  res = await request('/sync/pull', { token: tokenA })
  check('/sync/pull sebelum klaim ditolak', res.status === 403 && errorCode(res.body) === 'BELUM_KLAIM')

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { debts: [], payments: [] },
  })
  check('/sync/push sebelum klaim ditolak', res.status === 403 && errorCode(res.body) === 'BELUM_KLAIM')

  // 2. Kode undangan salah + batas 5 kegagalan per uid
  res = await request('/auth/claim', {
    method: 'POST',
    token: tokenA,
    body: { ...claimBody('Uji A'), invite_code: `${env.INVITE_CODE}-salah` },
  })
  check(
    'claim kode salah ditolak',
    res.status === 403 && errorCode(res.body) === 'KODE_UNDANGAN_SALAH',
  )

  const rateIp = newIp()
  for (let i = 0; i < 4; i += 1) {
    await getDb().insert(claim_attempts).values({
      id: newId(),
      firebase_uid: a.localId,
      ip: rateIp,
    })
  }
  res = await request('/auth/claim', {
    method: 'POST',
    token: tokenA,
    ip: rateIp,
    body: claimBody('Uji A'),
  })
  check(
    'claim ke-6 per uid kena RATE_LIMITED',
    res.status === 429 && errorCode(res.body) === 'RATE_LIMITED',
  )
  await getDb()
    .delete(claim_attempts)
    .where(inArray(claim_attempts.firebase_uid, [a.localId]))

  // 3. Klaim berhasil & idempoten
  res = await request('/auth/claim', { method: 'POST', token: tokenA, body: claimBody('Uji A') })
  const userIdA = String(res.body.user_id ?? '')
  userIds.add(userIdA)
  check(
    'claim A berhasil',
    res.status === 200 && userIdA.length > 0 && res.body.id === userIdA && res.body.email === a.email.toLowerCase(),
  )

  res = await request('/auth/claim', {
    method: 'POST',
    token: tokenA,
    body: { ...claimBody('Uji A'), invite_code: 'salah' },
  })
  check(
    'claim ulang A idempoten',
    res.status === 200 && res.body.user_id === userIdA,
  )

  res = await request('/auth/claim', { method: 'POST', token: tokenB, body: claimBody('Uji B') })
  const userIdB = String(res.body.user_id ?? '')
  userIds.add(userIdB)
  check('claim B berhasil', res.status === 200 && userIdB.length > 0)

  res = await request('/me', { token: tokenA })
  check(
    '/me dengan token sukses tanpa password_hash',
    res.status === 200 &&
      res.body.email === a.email.toLowerCase() &&
      !JSON.stringify(res.body).includes('password_hash'),
  )

  // 4. Pull dengan enam baris bersynced_at sama (sebelum B push lain)
  const pullTime = new Date(Math.floor(Date.now() / 1000) * 1000)
  const pullDebtIds = Array.from({ length: 3 }, () => randomUUID())
  const pullPaymentIds = Array.from({ length: 3 }, () => randomUUID())
  await getDb().insert(debts).values(
    pullDebtIds.map((id) => ({
      id,
      user_id: userIdB,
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
      user_id: userIdB,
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
    res = await request(`/sync/pull${query}`, { token: tokenB })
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

  // 5. Push
  const debtId1 = randomUUID()
  const paymentId1 = randomUUID()
  const initialDebt = debtPayload(debtId1)
  const initialPayment = paymentPayload(paymentId1, debtId1)

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { debts: [initialDebt], payments: [initialPayment] },
  })
  check(
    'push baru diterima',
    Boolean(res.body.accepted?.debts?.includes(debtId1)) &&
      Boolean(res.body.accepted?.payments?.includes(paymentId1)),
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { debts: [initialDebt], payments: [initialPayment] },
  })
  check('push updated_at sama ditolak not_newer', reasons(res.body, 'skipped').includes('not_newer'))

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: {
      debts: [debtPayload(debtId1, OLDER, { created_at: OLDER })],
      payments: [paymentPayload(paymentId1, debtId1, OLDER, { created_at: OLDER })],
    },
  })
  check('push lebih lama ditolak not_newer', reasons(res.body, 'skipped').includes('not_newer'))

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { debts: [debtPayload(debtId1, NEWER, { created_at: NEWER })] },
  })
  check('push lebih baru diterima', Boolean(res.body.accepted?.debts?.includes(debtId1)))

  const paymentId2 = randomUUID()
  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { payments: [paymentPayload(paymentId2, debtId1)] },
  })
  check(
    'payment ke catatan sendiri diterima',
    Boolean(res.body.accepted?.payments?.includes(paymentId2)),
  )

  const debtIdB = randomUUID()
  res = await request('/sync/push', {
    method: 'POST',
    token: tokenB,
    body: { debts: [debtPayload(debtIdB)] },
  })
  check('user B push catatan sendiri diterima', Boolean(res.body.accepted?.debts?.includes(debtIdB)))

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenB,
    body: {
      debts: [debtPayload(debtId1, MUCH_NEWER, { nama: 'Uji B mencoba mengambil alih' })],
    },
  })
  const skippedDebtB = ((res.body.skipped as Json[] | undefined) ?? []).find(
    (row) => row.entity === 'debts' && row.id === debtId1,
  )
  check(
    'B push debt milik A dengan updated_at lebih baru dan nama berbeda ditolak not_allowed',
    res.status === 200 && skippedDebtB?.reason === 'not_allowed',
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenB,
    body: { payments: [paymentPayload(paymentId1, debtIdB, MUCH_NEWER)] },
  })
  const skippedPaymentB = ((res.body.skipped as Json[] | undefined) ?? []).find(
    (row) => row.entity === 'payments' && row.id === paymentId1,
  )
  check(
    'B push payment milik A dengan debt_id = debtIdB dan updated_at lebih baru ditolak not_allowed',
    res.status === 200 && skippedPaymentB?.reason === 'not_allowed',
  )

  res = await request('/sync/pull?limit=500', { token: tokenA })
  const debtsA = (res.body.debts as Json[] | undefined) ?? []
  const paymentsA = (res.body.payments as Json[] | undefined) ?? []
  const debtA = debtsA.find((row) => row.id === debtId1)
  const paymentA = paymentsA.find((row) => row.id === paymentId1)
  check(
    'pull sebagai A: nama debtId1 dan debt_id paymentId1 tidak berubah',
    res.status === 200 && debtA?.nama === 'Data uji' && paymentA?.debt_id === debtId1,
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { payments: [paymentPayload(randomUUID(), debtIdB)] },
  })
  check(
    'payment ke catatan user lain ditolak not_allowed',
    reasons(res.body, 'skipped').includes('not_allowed'),
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { payments: [paymentPayload(randomUUID(), randomUUID())] },
  })
  check(
    'payment ke debt tidak ada ditolak not_allowed',
    reasons(res.body, 'skipped').includes('not_allowed'),
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { debts: [debtPayload(randomUUID(), PAST, { arah: 'salah' })] },
  })
  check('arah invalid ditolak', reasons(res.body, 'rejected').includes('invalid_payload'))

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { payments: [paymentPayload(randomUUID(), debtId1, PAST, { nominal: -1 })] },
  })
  check('nominal negatif ditolak', reasons(res.body, 'rejected').includes('invalid_payload'))

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { debts: [debtPayload(randomUUID(), PAST, { tanggal_pinjam: '2026-02-31' })] },
  })
  check('tanggal 31 Februari ditolak', reasons(res.body, 'rejected').includes('invalid_payload'))

  const future = new Date(Date.now() + 11 * 60 * 1000).toISOString()
  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { debts: [debtPayload(randomUUID(), future)] },
  })
  check(
    'updated_at di depan ditolak timestamp_in_future',
    reasons(res.body, 'rejected').includes('timestamp_in_future'),
  )

  res = await request('/sync/push', {
    method: 'POST',
    token: tokenA,
    body: { debts: [debtPayload(randomUUID(), PAST, { created_at: future })] },
  })
  check(
    'created_at di depan ditolak timestamp_in_future',
    reasons(res.body, 'rejected').includes('timestamp_in_future'),
  )

  // 6. Isolasi antar pengguna
  res = await request('/sync/pull?limit=500', { token: tokenB })
  const debtsB = (res.body.debts as Json[] | undefined) ?? []
  check(
    'isolasi dua pengguna',
    res.status === 200 &&
      debtsB.some((row) => row.id === debtIdB) &&
      debtsB.every((row) => row.id !== debtId1),
  )

  console.log(`\nHasil: ${pass} PASS, ${fail} FAIL`)
} finally {
  try {
    await cleanupScope()
    check('cleanup data uji', true)
  } catch {
    check('cleanup data uji', false)
  }
}

process.exitCode = fail > 0 ? 1 : 0
