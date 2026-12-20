import type { Context } from 'hono'

import { getEnv } from '../config/env.js'
import { clientIp } from '../utils/ip.js'
import { signAccessToken } from '../utils/jwt.js'
import { badRequest, tooMany, unauthorized } from '../utils/errors.js'
import {
  assertPasswordBytes,
  compareDummyPassword,
  hashPassword,
  verifyPassword,
} from '../utils/password.js'
import {
  constantTimeEqual,
  newFamilyId,
  newId,
  newRefreshToken,
  sha256,
} from '../utils/token.js'

const WINDOW_MS = 15 * 60 * 1000
const LOGIN_LIMIT = 5
const REGISTER_LIMIT = 10
const ADMIN_RESET_LIMIT = 10
const REFRESH_RETRY_MS = 90 * 1000
const REFRESH_TTL_MS = 30 * 24 * 60 * 60 * 1000
const ACCESS_TTL_SECONDS = 15 * 60

export interface AuthUser {
  id: string
  user_id: string
  nama: string
  email: string
  nomor_wa: string | null
  password_hash: string
}

export interface RefreshInfo {
  id: string
  user_id: string
  family_id: string
  replaced_at: Date | null
  retry_used: boolean
  revoked_at: Date | null
  expires_at: Date
}

export interface AuthRepository {
  findUserByEmail(email: string): Promise<AuthUser | null>
  findUserById(id: string): Promise<AuthUser | null>
  createUser(data: {
    nama: string
    email: string
    nomor_wa: string | null
    password_hash: string
  }): Promise<AuthUser>
  countAttempts(filter: {
    kind: string
    email?: string
    ip?: string
    success?: boolean
    since: Date
  }): Promise<number>
  recordAttempt(data: {
    user_id?: string | null
    email?: string | null
    ip?: string | null
    kind: string
    success: boolean
  }): Promise<void>
  findRefreshByHash(token_hash: string): Promise<RefreshInfo | null>
  insertRefreshToken(data: {
    user_id: string
    family_id: string
    token_hash: string
    expires_at: Date
  }): Promise<void>
  rotateActiveToken(
    id: string,
    next_token_hash: string,
  ): Promise<{ user_id: string; family_id: string } | null>
  rotateRetryToken(
    id: string,
    next_token_hash: string,
  ): Promise<{ user_id: string; family_id: string } | null>
  revokeFamily(family_id: string): Promise<void>
  resetPasswordAndRevoke(userId: string, password_hash: string): Promise<void>
}

export interface TokenPair {
  access_token: string
  refresh_token: string
  token_type: 'Bearer'
  expires_in: number
}

export interface AuthResult extends TokenPair {
  user: {
    id: string
    user_id: string
    nama: string
    email: string
    nomor_wa: string | null
  }
}

export interface RegisterInput {
  nama: string
  email: string
  password: string
  invite_code: string
  nomor_wa?: string | null
}

export interface LoginInput {
  email: string
  password: string
}

export class AuthService {
  constructor(private readonly repo: AuthRepository) {}

  async register(input: RegisterInput, c: Context): Promise<AuthResult> {
    const ip = clientIp(c)
    const origin = { kind: 'register', email: input.email, ip }
    await this.enforceLimit(origin, REGISTER_LIMIT, false)
    await this.repo.recordAttempt({ ...origin, success: false })

    if (!constantTimeEqual(input.invite_code, getEnv().INVITE_CODE)) {
      throw unauthorized('Kode undangan tidak valid', 'INVALID_INVITE')
    }

    assertPasswordBytes(input.password)
    const existing = await this.repo.findUserByEmail(input.email)
    if (existing) throw badRequest('Email sudah terdaftar', 'EMAIL_EXISTS')

    const user = await this.repo.createUser({
      nama: input.nama,
      email: input.email,
      nomor_wa: input.nomor_wa ?? null,
      password_hash: await hashPassword(input.password),
    })
    await this.repo.recordAttempt({ ...origin, success: true })
    const tokens = await this.issueTokens(user.id)
    return { user: this.profile(user), ...tokens }
  }

  async login(input: LoginInput, c: Context): Promise<AuthResult> {
    const ip = clientIp(c)
    const origin = { kind: 'login', email: input.email, ip }
    await this.enforceLimit(origin, LOGIN_LIMIT, false)

    const user = await this.repo.findUserByEmail(input.email)
    if (!user) {
      await compareDummyPassword(input.password)
      await this.repo.recordAttempt({ ...origin, success: false })
      throw unauthorized('Email atau password salah', 'INVALID_CREDENTIALS')
    }

    const valid = await verifyPassword(input.password, user.password_hash)
    if (!valid) {
      await this.repo.recordAttempt({ user_id: user.id, ...origin, success: false })
      throw unauthorized('Email atau password salah', 'INVALID_CREDENTIALS')
    }

    await this.repo.recordAttempt({ user_id: user.id, ...origin, success: true })
    const tokens = await this.issueTokens(user.id)
    return { user: this.profile(user), ...tokens }
  }

  async refresh(refreshToken: string): Promise<TokenPair> {
    const token_hash = sha256(refreshToken)
    const row = await this.repo.findRefreshByHash(token_hash)
    if (!row) throw unauthorized('Refresh token tidak valid', 'INVALID_REFRESH')

    const now = Date.now()
    if (row.revoked_at || row.expires_at.getTime() <= now) {
      await this.repo.revokeFamily(row.family_id)
      throw unauthorized('Refresh token tidak valid', 'INVALID_REFRESH')
    }

    if (!row.replaced_at) {
      const nextRefreshToken = newRefreshToken()
      const rotated = await this.repo.rotateActiveToken(row.id, sha256(nextRefreshToken))
      if (rotated) {
        // Repository sudah menyimpan token hasil rotasi; jangan disisipkan lagi.
        return this.tokenPair(rotated.user_id, nextRefreshToken)
      }
      await this.repo.revokeFamily(row.family_id)
      throw unauthorized('Refresh token sudah dipakai', 'REFRESH_REUSED')
    }

    // Batas bawah sengaja tidak dicek: jam aplikasi bisa beberapa puluh ms lebih lambat
    // dari jam DB. Jendela 90 detik tetap diverifikasi oleh SQL (now() di DB).
    const age = now - row.replaced_at.getTime()
    if (!row.retry_used && age <= REFRESH_RETRY_MS) {
      const nextRefreshToken = newRefreshToken()
      const rotated = await this.repo.rotateRetryToken(row.id, sha256(nextRefreshToken))
      if (rotated) {
        return this.tokenPair(rotated.user_id, nextRefreshToken)
      }
    }

    await this.repo.revokeFamily(row.family_id)
    throw unauthorized('Refresh token sudah dipakai atau kedaluwarsa', 'REFRESH_REUSED')
  }

  async logout(refreshToken: string): Promise<void> {
    const row = await this.repo.findRefreshByHash(sha256(refreshToken))
    if (row) await this.repo.revokeFamily(row.family_id)
  }

  async adminReset(email: string, c: Context): Promise<{ email: string; temporary_password: string }> {
    const provided = c.req.header('x-admin-secret')
    if (!provided || !constantTimeEqual(provided, getEnv().ADMIN_SECRET)) {
      throw unauthorized('Kredensial admin tidak valid', 'INVALID_ADMIN_SECRET')
    }

    const ip = clientIp(c)
    await this.enforceLimit({ kind: 'admin_reset', email, ip }, ADMIN_RESET_LIMIT, false)

    const user = await this.repo.findUserByEmail(email)
    if (!user) throw badRequest('User tidak ditemukan', 'USER_NOT_FOUND')

    const temporaryPassword = newRefreshToken()
    await this.repo.resetPasswordAndRevoke(user.id, await hashPassword(temporaryPassword))
    await this.repo.recordAttempt({
      user_id: user.id,
      kind: 'admin_reset',
      email,
      ip,
      success: true,
    })
    return { email, temporary_password: temporaryPassword }
  }

  async me(userId: string): Promise<{
    id: string
    user_id: string
    nama: string
    email: string
    nomor_wa: string | null
  }> {
    const user = await this.repo.findUserById(userId)
    if (!user) throw unauthorized('Akun tidak ditemukan', 'USER_NOT_FOUND')
    return this.profile(user)
  }

  private profile(user: AuthUser) {
    return {
      id: user.id,
      user_id: user.user_id,
      nama: user.nama,
      email: user.email,
      nomor_wa: user.nomor_wa,
    }
  }

  private async issueTokens(
    userId: string,
    family_id = newFamilyId(),
    refresh_token = newRefreshToken(),
  ): Promise<TokenPair> {
    await this.repo.insertRefreshToken({
      user_id: userId,
      family_id,
      token_hash: sha256(refresh_token),
      expires_at: new Date(Date.now() + REFRESH_TTL_MS),
    })
    return this.tokenPair(userId, refresh_token)
  }

  private async tokenPair(userId: string, refresh_token: string): Promise<TokenPair> {
    return {
      access_token: await signAccessToken(userId),
      refresh_token,
      token_type: 'Bearer',
      expires_in: ACCESS_TTL_SECONDS,
    }
  }

  private async enforceLimit(
    origin: { kind: string; email?: string; ip?: string | null },
    limit: number,
    failuresOnly: boolean,
  ): Promise<void> {
    const filter = {
      kind: origin.kind,
      since: new Date(Date.now() - WINDOW_MS),
      ...(failuresOnly ? { success: false } : {}),
    }
    const messages = [
      'Terlalu banyak percobaan. Coba lagi dalam 15 menit.',
    ]
    if (origin.email) {
      const total = await this.repo.countAttempts({ ...filter, email: origin.email })
      if (total >= limit) throw tooMany(messages[0], 'RATE_LIMITED')
    }
    if (origin.ip) {
      const total = await this.repo.countAttempts({ ...filter, ip: origin.ip })
      if (total >= limit) throw tooMany(messages[0], 'RATE_LIMITED')
    }
  }
}
