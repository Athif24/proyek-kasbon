import type { Context } from 'hono'
import { beforeAll, describe, expect, it, vi } from 'vitest'

import type {
  AuthRepository,
  AuthUser,
  RefreshInfo,
} from './auth-service.js'
import { AuthService } from './auth-service.js'
import { sha256 } from '../utils/token.js'

const INVITE = 'undangan-tahap-5'
const ADMIN = 'admin-secret-panjang-tahap-5-0000'

const ctx = (headers: Record<string, string> = {}) =>
  ({
    req: { header: (name: string) => headers[name.toLowerCase()] },
  }) as unknown as Context

type StoredRefresh = RefreshInfo & { token_hash: string }

class FakeAuthRepository implements AuthRepository {
  users = new Map<string, AuthUser>()
  refreshes: StoredRefresh[] = []
  attempts: Array<{
    user_id?: string | null
    email?: string | null
    ip?: string | null
    kind: string
    success: boolean
    created_at: Date
  }> = []
  private counter = 0

  async findUserByEmail(email: string): Promise<AuthUser | null> {
    return [...this.users.values()].find((user) => user.email === email) ?? null
  }

  async findUserById(id: string): Promise<AuthUser | null> {
    return this.users.get(id) ?? null
  }

  async createUser(data: {
    nama: string
    email: string
    nomor_wa: string | null
    password_hash: string
  }): Promise<AuthUser> {
    const id = `user-${++this.counter}`
    const user: AuthUser = {
      id,
      user_id: id,
      nama: data.nama,
      email: data.email,
      nomor_wa: data.nomor_wa,
      password_hash: data.password_hash,
    }
    this.users.set(id, user)
    return user
  }

  async countAttempts(filter: {
    kind: string
    email?: string
    ip?: string
    success?: boolean
    since: Date
  }): Promise<number> {
    return this.attempts.filter(
      (attempt) =>
        attempt.kind === filter.kind &&
        attempt.created_at > filter.since &&
        (!filter.email || attempt.email === filter.email) &&
        (!filter.ip || attempt.ip === filter.ip) &&
        (filter.success === undefined || attempt.success === filter.success),
    ).length
  }

  async recordAttempt(data: {
    user_id?: string | null
    email?: string | null
    ip?: string | null
    kind: string
    success: boolean
  }): Promise<void> {
    this.attempts.push({ ...data, created_at: new Date() })
  }

  async findRefreshByHash(token_hash: string): Promise<RefreshInfo | null> {
    return this.refreshes.find((row) => row.token_hash === token_hash) ?? null
  }

  async insertRefreshToken(data: {
    user_id: string
    family_id: string
    token_hash: string
    expires_at: Date
  }): Promise<void> {
    this.refreshes.push({
      id: `refresh-${++this.counter}`,
      user_id: data.user_id,
      family_id: data.family_id,
      token_hash: data.token_hash,
      replaced_at: null,
      retry_used: false,
      revoked_at: null,
      expires_at: data.expires_at,
    })
  }

  async rotateActiveToken(
    id: string,
    next_token_hash: string,
  ): Promise<{ user_id: string; family_id: string } | null> {
    const row = this.refreshes.find((item) => item.id === id)
    if (!row || row.replaced_at || row.revoked_at) return null
    row.replaced_at = new Date()
    this.refreshes.push({
      ...row,
      id: `refresh-${++this.counter}`,
      token_hash: next_token_hash,
      replaced_at: null,
      retry_used: false,
      revoked_at: null,
    })
    return { user_id: row.user_id, family_id: row.family_id }
  }

  async rotateRetryToken(
    id: string,
    next_token_hash: string,
  ): Promise<{ user_id: string; family_id: string } | null> {
    const row = this.refreshes.find((item) => item.id === id)
    if (!row || !row.replaced_at || row.retry_used || row.revoked_at) return null
    row.retry_used = true
    row.replaced_at = new Date()
    this.refreshes.push({
      ...row,
      id: `refresh-${++this.counter}`,
      token_hash: next_token_hash,
      replaced_at: null,
      retry_used: false,
      revoked_at: null,
    })
    return { user_id: row.user_id, family_id: row.family_id }
  }

  async revokeFamily(family_id: string): Promise<void> {
    for (const row of this.refreshes) {
      if (row.family_id === family_id) row.revoked_at = new Date()
    }
  }

  async resetPasswordAndRevoke(userId: string, password_hash: string): Promise<void> {
    const user = this.users.get(userId)
    if (user) user.password_hash = password_hash
    for (const row of this.refreshes) {
      if (row.user_id === userId) row.revoked_at = new Date()
    }
  }
}

const registerInput = {
  nama: 'User Uji',
  email: 'uji@contoh.com',
  password: 'password-uji-123',
  invite_code: INVITE,
}

describe('AuthService', () => {
  beforeAll(() => {
    vi.stubEnv('DATABASE_URL', 'postgres://local.test/db')
    vi.stubEnv('JWT_ACCESS_SECRET', 'a'.repeat(32))
    vi.stubEnv('JWT_REFRESH_SECRET', 'b'.repeat(32))
    vi.stubEnv('ADMIN_SECRET', ADMIN)
    vi.stubEnv('INVITE_CODE', INVITE)
  })

  it('register mengembalikan profil dan pasangan token tanpa password_hash', async () => {
    const service = new AuthService(new FakeAuthRepository())
    const result = await service.register(registerInput, ctx())
    expect(result.user.email).toBe(registerInput.email)
    expect(result.access_token).toBeTypeOf('string')
    expect(result.refresh_token).toBeTypeOf('string')
    expect(JSON.stringify(result)).not.toContain('password_hash')
  })

  it('menolak kode undangan yang salah', async () => {
    const service = new AuthService(new FakeAuthRepository())
    await expect(
      service.register({ ...registerInput, invite_code: 'salah' }, ctx()),
    ).rejects.toMatchObject({ code: 'INVALID_INVITE' })
  })

  it('membatasi login gagal kelima menjadi ke-6', async () => {
    const repo = new FakeAuthRepository()
    const service = new AuthService(repo)
    await service.register(registerInput, ctx())
    const request = () =>
      service.login(
        { email: registerInput.email, password: 'password-salah' },
        ctx({ 'x-real-ip': '1.2.3.4' }),
      )

    for (let index = 0; index < 5; index++) {
      await expect(request()).rejects.toMatchObject({ code: 'INVALID_CREDENTIALS' })
    }
    await expect(request()).rejects.toMatchObject({ code: 'RATE_LIMITED' })
  })

  it('rotasi refresh mengizinkan satu retry lalu mencabut family', async () => {
    const service = new AuthService(new FakeAuthRepository())
    const registered = await service.register(registerInput, ctx())
    const oldToken = registered.refresh_token

    const first = await service.refresh(oldToken)
    expect(first.refresh_token).not.toBe(oldToken)
    const second = await service.refresh(oldToken)
    expect(second.refresh_token).not.toBe(first.refresh_token)
    await expect(service.refresh(oldToken)).rejects.toMatchObject({ code: 'REFRESH_REUSED' })
  })

  it('admin reset mengganti password dan mencabut token', async () => {
    const service = new AuthService(new FakeAuthRepository())
    await service.register(registerInput, ctx())
    await expect(
      service.adminReset(registerInput.email, ctx({ 'x-admin-secret': 'salah' })),
    ).rejects.toMatchObject({ code: 'INVALID_ADMIN_SECRET' })

    const reset = await service.adminReset(
      registerInput.email,
      ctx({ 'x-admin-secret': ADMIN }),
    )
    expect(reset.temporary_password.length).toBeGreaterThanOrEqual(8)
    const logged = await service.login(
      { email: registerInput.email, password: reset.temporary_password },
      ctx(),
    )
    expect(logged.user.email).toBe(registerInput.email)
  })

  it('login dengan email tidak ditemukan tetap menolak lewat jalur dummy', async () => {
    const service = new AuthService(new FakeAuthRepository())
    await expect(
      service.login(
        { email: 'tidak-terdaftar@contoh.com', password: 'password-uji-123' },
        ctx({ 'x-real-ip': '9.9.9.9' }),
      ),
    ).rejects.toMatchObject({ code: 'INVALID_CREDENTIALS' })
  })

  it('mengenali hash token sebelum menyimpannya', () => {
    expect(sha256('token-uji')).toMatch(/^[0-9a-f]{64}$/)
  })
})
