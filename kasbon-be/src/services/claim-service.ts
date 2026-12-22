import type { Context } from 'hono'

import { getEnv } from '../config/env.js'
import { badRequest, forbidden, tooMany, unauthorized } from '../utils/errors.js'
import { clientIp } from '../utils/ip.js'
import { constantTimeEqual, newId } from '../utils/token.js'
import { claimSchema } from '../validators/claim-validator.js'

const WINDOW_MS = 15 * 60 * 1000
const CLAIM_UID_LIMIT = 5
const CLAIM_IP_LIMIT = 10

export interface ClaimUser {
  id: string
  user_id: string
  firebase_uid: string
  nama: string
  email: string
  nomor_wa: string | null
}

export interface ClaimRepository {
  findUserIdByFirebaseUid(firebaseUid: string): Promise<string | null>
  findUserByFirebaseUid(firebaseUid: string): Promise<ClaimUser | null>
  findUserById(id: string): Promise<ClaimUser | null>
  createUser(data: {
    firebase_uid: string
    nama: string
    email: string
    nomor_wa: string | null
  }): Promise<ClaimUser>
  countRecentFailures(filter: {
    firebase_uid?: string
    ip?: string
    since: Date
  }): Promise<number>
  recordFailure(data: { firebase_uid: string; ip: string | null }): Promise<void>
}

export class ClaimService {
  constructor(
    private readonly repo: ClaimRepository,
    private readonly now: () => Date = () => new Date(),
  ) {}

  async claim(
    input: unknown,
    identity: { firebaseUid: string; email?: string },
    c: Context,
  ) {
    const body = claimSchema.parse(input)
    if (!identity.email) {
      throw badRequest('Token tidak memiliki klaim email', 'EMAIL_TIDAK_ADA')
    }

    const existing = await this.repo.findUserByFirebaseUid(identity.firebaseUid)
    if (existing) return this.profile(existing)

    const ip = clientIp(c)
    await this.enforceLimit(identity.firebaseUid, ip)

    if (!constantTimeEqual(body.invite_code, getEnv().INVITE_CODE)) {
      await this.repo.recordFailure({ firebase_uid: identity.firebaseUid, ip })
      throw forbidden('Kode undangan tidak valid', 'KODE_UNDANGAN_SALAH')
    }

    let created: ClaimUser
    try {
      created = await this.repo.createUser({
        firebase_uid: identity.firebaseUid,
        nama: body.nama,
        email: identity.email,
        nomor_wa: body.nomor_wa ?? null,
      })
    } catch (error) {
      // Race pada unique index firebase_uid: request paralel sudah membuat baris.
      const raced = await this.repo.findUserByFirebaseUid(identity.firebaseUid)
      if (raced) return this.profile(raced)
      throw error
    }
    return this.profile(created)
  }

  async me(userId: string) {
    const user = await this.repo.findUserById(userId)
    if (!user) throw unauthorized('Akun tidak ditemukan', 'USER_NOT_FOUND')
    return this.profile(user)
  }

  private async enforceLimit(firebaseUid: string, ip: string | null): Promise<void> {
    const since = new Date(this.now().getTime() - WINDOW_MS)
    const byUid = await this.repo.countRecentFailures({ firebase_uid: firebaseUid, since })
    if (byUid >= CLAIM_UID_LIMIT) {
      throw tooMany('Terlalu banyak percobaan. Coba lagi dalam 15 menit.', 'RATE_LIMITED')
    }
    if (ip) {
      const byIp = await this.repo.countRecentFailures({ ip, since })
      if (byIp >= CLAIM_IP_LIMIT) {
        throw tooMany('Terlalu banyak percobaan. Coba lagi dalam 15 menit.', 'RATE_LIMITED')
      }
    }
  }

  private profile(user: ClaimUser) {
    return {
      id: user.id,
      user_id: user.user_id,
      nama: user.nama,
      email: user.email,
      nomor_wa: user.nomor_wa,
    }
  }
}
