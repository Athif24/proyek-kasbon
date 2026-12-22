import { generateKeyPairSync } from 'node:crypto'
import { createLocalJWKSet, SignJWT } from 'jose'
import { describe, expect, it } from 'vitest'

import { AppError } from './errors.js'
import {
  createJwksKeyResolver,
  verifyFirebaseIdToken,
  type KeyResolver,
} from './firebase-token.js'

const PROJECT_ID = 'kasbon-uji'
const NOW = new Date('2026-01-01T00:00:00.000Z')
const NOW_SEC = Math.floor(NOW.getTime() / 1000)

function keyPair() {
  return generateKeyPairSync('rsa', { modulusLength: 2048 })
}

const keys = keyPair()
const otherKeys = keyPair()

const jwk = {
  ...keys.publicKey.export({ format: 'jwk' }),
  alg: 'RS256',
  use: 'sig',
  kid: 'k1',
}
const localResolver = createLocalJWKSet({ keys: [jwk] })

interface SignOptions {
  key?: typeof keys.privateKey
  alg?: 'RS256' | 'HS256'
  sub?: string
  email?: string | null
  issuer?: string
  audience?: string
  iat?: number
  exp?: number
  authTime?: number
  omitExp?: boolean
  omitIat?: boolean
}

async function signToken(options: SignOptions = {}): Promise<string> {
  const {
    key = keys.privateKey,
    alg = 'RS256',
    sub = 'firebase-uid-1',
    email = 'Uji@Example.COM',
    issuer = `https://securetoken.google.com/${PROJECT_ID}`,
    audience = PROJECT_ID,
    iat = NOW_SEC - 30,
    exp = NOW_SEC + 3600,
    authTime = NOW_SEC - 120,
    omitExp = false,
    omitIat = false,
  } = options

  let jwt = new SignJWT({
    auth_time: authTime,
    ...(email !== null ? { email } : {}),
  })
    .setProtectedHeader({ alg, kid: 'k1' })
    .setIssuer(issuer)
    .setAudience(audience)
    .setSubject(sub)
  if (!omitIat) jwt = jwt.setIssuedAt(iat)
  if (!omitExp) jwt = jwt.setExpirationTime(exp)

  const signKey = alg === 'HS256' ? new Uint8Array(32).fill(7) : key
  return jwt.sign(signKey)
}

const verify = (token: string, keyResolver: KeyResolver = localResolver) =>
  verifyFirebaseIdToken(token, {
    projectId: PROJECT_ID,
    keyResolver,
    now: () => NOW,
  })

describe('verifyFirebaseIdToken', () => {
  it('menerima ID token RS256 yang valid', async () => {
    const identity = await verify(await signToken())
    expect(identity).toEqual({ firebaseUid: 'firebase-uid-1', email: 'uji@example.com' })
  })

  it('menolak token kedaluwarsa dengan 401', async () => {
    await expect(verify(await signToken({ exp: NOW_SEC - 10 }))).rejects.toMatchObject({
      status: 401,
      code: 'INVALID_TOKEN',
    })
  })

  it('menolak issuer salah dengan 401', async () => {
    await expect(
      verify(await signToken({ issuer: 'https://securetoken.google.com/proyek-lain' })),
    ).rejects.toMatchObject({ status: 401, code: 'INVALID_TOKEN' })
  })

  it('menolak audience salah dengan 401', async () => {
    await expect(verify(await signToken({ audience: 'proyek-lain' }))).rejects.toMatchObject({
      status: 401,
      code: 'INVALID_TOKEN',
    })
  })

  it('menolak sub kosong dengan 401', async () => {
    await expect(verify(await signToken({ sub: '' }))).rejects.toMatchObject({
      status: 401,
      code: 'INVALID_TOKEN',
    })
  })

  it('menolak tanda tangan dari kunci lain dengan 401', async () => {
    await expect(
      verify(await signToken({ key: otherKeys.privateKey })),
    ).rejects.toMatchObject({ status: 401, code: 'INVALID_TOKEN' })
  })

  it('menolak alg bukan RS256 dengan 401', async () => {
    await expect(verify(await signToken({ alg: 'HS256' }))).rejects.toMatchObject({
      status: 401,
      code: 'INVALID_TOKEN',
    })
  })

  it('menolak auth_time di masa depan dengan 401', async () => {
    await expect(verify(await signToken({ authTime: NOW_SEC + 300 }))).rejects.toMatchObject({
      status: 401,
      code: 'INVALID_TOKEN',
    })
  })

  it('menolak iat di luar toleransi jam dengan 401', async () => {
    await expect(verify(await signToken({ iat: NOW_SEC + 120 }))).rejects.toMatchObject({
      status: 401,
      code: 'INVALID_TOKEN',
    })
  })

  it('mengizinkan iat/auth_time sedikit di masa depan dalam toleransi 60 detik', async () => {
    const identity = await verify(await signToken({ iat: NOW_SEC + 30, authTime: NOW_SEC + 30 }))
    expect(identity.firebaseUid).toBe('firebase-uid-1')
  })

  it('mewajibkan exp dan iat', async () => {
    await expect(verify(await signToken({ omitExp: true }))).rejects.toMatchObject({
      status: 401,
      code: 'INVALID_TOKEN',
    })
    await expect(verify(await signToken({ omitIat: true }))).rejects.toMatchObject({
      status: 401,
      code: 'INVALID_TOKEN',
    })
  })

  it('mengembalikan email undefined bila klaim email tidak ada', async () => {
    const identity = await verify(await signToken({ email: null }))
    expect(identity.email).toBeUndefined()
  })

  it('mengembalikan 503 KEY_FETCH_FAILED bila gagal mengambil kunci Google', async () => {
    const failingResolver = createJwksKeyResolver(async () => {
      throw new Error('network down')
    })
    await expect(verify(await signToken(), failingResolver)).rejects.toBeInstanceOf(AppError)
    await expect(verify(await signToken(), failingResolver)).rejects.toMatchObject({
      status: 503,
      code: 'KEY_FETCH_FAILED',
    })

    const badStatusResolver = createJwksKeyResolver(
      async () => new Response('bad', { status: 502 }),
    )
    await expect(verify(await signToken(), badStatusResolver)).rejects.toMatchObject({
      status: 503,
      code: 'KEY_FETCH_FAILED',
    })

    const badJsonResolver = createJwksKeyResolver(
      async () => new Response('not-json', { status: 200 }),
    )
    await expect(verify(await signToken(), badJsonResolver)).rejects.toMatchObject({
      status: 503,
      code: 'KEY_FETCH_FAILED',
    })
  })
})
