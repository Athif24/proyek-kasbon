import { describe, expect, it } from 'vitest'

import { createApp } from './app.js'
import type { ProfileService } from './services/profile-service.js'
import type { SyncService } from './services/sync-service.js'
import { serviceUnavailable, unauthorized } from './utils/errors.js'
import { profileSchema } from './validators/profile-validator.js'

const fakeProfile = {
  createProfile: async (input: unknown) => {
    profileSchema.parse(input)
    return { id: 'id-1', user_id: 'id-1', nama: 'Uji', email: 'a@b.com', nomor_wa: null }
  },
  me: async (userId: string) => ({ id: userId, user_id: userId }),
} as unknown as ProfileService

const app = createApp({
  profileService: fakeProfile,
  syncService: {} as SyncService,
  authMiddleware: {
    verifyToken: async (token) => {
      if (token === 'valid-token') {
        return { firebaseUid: 'uid-1', email: 'a@b.com' }
      }
      if (token === 'key-fail') {
        throw serviceUnavailable('Kunci publik Google tidak dapat diambil', 'KEY_FETCH_FAILED')
      }
      throw unauthorized('Token ID Firebase tidak valid', 'INVALID_TOKEN')
    },
    findUserIdByFirebaseUid: async (firebaseUid) =>
      firebaseUid === 'uid-claimed' ? 'id-1' : null,
  },
})

const auth = { authorization: 'Bearer valid-token' }

describe('app HTTP', () => {
  it('menyediakan /health', async () => {
    const response = await app.request('/health')
    expect(response.status).toBe(200)
    expect(await response.json()).toEqual({ status: 'ok' })
  })

  it('memakai format error konsisten untuk route tidak ditemukan', async () => {
    const response = await app.request('/tidak-ada')
    expect(response.status).toBe(404)
    const body = (await response.json()) as { error: { code: string; message: string } }
    expect(body.error.code).toBe('NOT_FOUND')
    expect(body.error.message).toBeTypeOf('string')
  })

  it('mengembalikan 401 MISSING_TOKEN tanpa token', async () => {
    const response = await app.request('/me')
    expect(response.status).toBe(401)
    const body = (await response.json()) as { error: { code: string } }
    expect(body.error.code).toBe('MISSING_TOKEN')
  })

  it('mengembalikan 401 INVALID_TOKEN untuk token tidak valid', async () => {
    const response = await app.request('/auth/profile', {
      method: 'POST',
      headers: { authorization: 'Bearer bad-token', 'content-type': 'application/json' },
      body: JSON.stringify({ nama: 'Uji' }),
    })
    expect(response.status).toBe(401)
    const body = (await response.json()) as { error: { code: string } }
    expect(body.error.code).toBe('INVALID_TOKEN')
  })

  it('mengembalikan 503 KEY_FETCH_FAILED saat gagal mengambil kunci', async () => {
    const response = await app.request('/me', {
      headers: { authorization: 'Bearer key-fail' },
    })
    expect(response.status).toBe(503)
    const body = (await response.json()) as { error: { code: string } }
    expect(body.error.code).toBe('KEY_FETCH_FAILED')
  })

  it('mengembalikan 403 BELUM_ADA_PROFIL bila uid belum punya baris users', async () => {
    const response = await app.request('/me', { headers: auth })
    expect(response.status).toBe(403)
    const body = (await response.json()) as { error: { code: string } }
    expect(body.error.code).toBe('BELUM_ADA_PROFIL')
  })

  it('mengembalikan VALIDATION_ERROR untuk body tidak lengkap pada /auth/profile', async () => {
    const response = await app.request('/auth/profile', {
      method: 'POST',
      headers: { ...auth, 'content-type': 'application/json' },
      body: JSON.stringify({ nomor_wa: '08123' }),
    })
    expect(response.status).toBe(400)
    const body = (await response.json()) as { error: { code: string } }
    expect(body.error.code).toBe('VALIDATION_ERROR')
  })

  it('mengembalikan 200 untuk /auth/profile dengan token valid', async () => {
    const response = await app.request('/auth/profile', {
      method: 'POST',
      headers: { ...auth, 'content-type': 'application/json' },
      body: JSON.stringify({ nama: 'Uji' }),
    })
    expect(response.status).toBe(200)
    expect(await response.json()).toMatchObject({ id: 'id-1', user_id: 'id-1' })
  })

  it('membatasi body lebih dari 1 MB', async () => {
    const response = await app.request('/auth/profile', {
      method: 'POST',
      headers: { ...auth, 'content-type': 'application/json' },
      body: JSON.stringify({ nama: 'x'.repeat(1024 * 1024) }),
    })
    expect(response.status).toBe(413)
    const body = (await response.json()) as { error: { code: string } }
    expect(body.error.code).toBe('BODY_TOO_LARGE')
  })
})
