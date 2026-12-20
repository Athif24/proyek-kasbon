import { describe, expect, it } from 'vitest'

import { createApp } from './app.js'
import type { AuthService } from './services/auth-service.js'
import type { SyncService } from './services/sync-service.js'

const app = createApp({
  authService: {} as AuthService,
  syncService: {} as SyncService,
})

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

  it('mengembalikan VALIDATION_ERROR untuk body tidak lengkap', async () => {
    const response = await app.request('/auth/register', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ nama: 'Tanpa email' }),
    })
    expect(response.status).toBe(400)
    const body = (await response.json()) as { error: { code: string } }
    expect(body.error.code).toBe('VALIDATION_ERROR')
  })

  it('membatasi body lebih dari 1 MB', async () => {
    const response = await app.request('/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email: 'a@b.com', password: 'x'.repeat(1024 * 1024) }),
    })
    expect(response.status).toBe(413)
    const body = (await response.json()) as { error: { code: string } }
    expect(body.error.code).toBe('BODY_TOO_LARGE')
  })
})
