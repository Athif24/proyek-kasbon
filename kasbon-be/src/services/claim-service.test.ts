import type { Context } from 'hono'
import { beforeAll, describe, expect, it } from 'vitest'

import type { ClaimRepository, ClaimUser } from './claim-service.js'
import { ClaimService } from './claim-service.js'
import { newId } from '../utils/token.js'

const INVITE = 'kode-undangan-panjang-0001'
const NOW = new Date('2026-01-01T00:00:00.000Z')
const IP = '203.0.113.7'

const ctx = (ip: string | null = IP) =>
  ({
    req: {
      header: (name: string) => (name.toLowerCase() === 'x-real-ip' && ip ? ip : undefined),
    },
  }) as unknown as Context

interface Failure {
  firebase_uid: string
  ip: string | null
  created_at: Date
}

class FakeClaimRepository implements ClaimRepository {
  users = new Map<string, ClaimUser>()
  failures: Failure[] = []

  async findUserIdByFirebaseUid(firebaseUid: string): Promise<string | null> {
    for (const user of this.users.values()) {
      if (user.firebase_uid === firebaseUid) return user.id
    }
    return null
  }

  async findUserByFirebaseUid(firebaseUid: string): Promise<ClaimUser | null> {
    return [...this.users.values()].find((u) => u.firebase_uid === firebaseUid) ?? null
  }

  async findUserById(id: string): Promise<ClaimUser | null> {
    return this.users.get(id) ?? null
  }

  async createUser(data: {
    firebase_uid: string
    nama: string
    email: string
    nomor_wa: string | null
  }): Promise<ClaimUser> {
    const id = newId()
    const user: ClaimUser = { id, user_id: id, ...data }
    this.users.set(id, user)
    return user
  }

  async countRecentFailures(filter: {
    firebase_uid?: string
    ip?: string
    since: Date
  }): Promise<number> {
    return this.failures.filter(
      (f) =>
        f.created_at > filter.since &&
        (!filter.firebase_uid || f.firebase_uid === filter.firebase_uid) &&
        (!filter.ip || f.ip === filter.ip),
    ).length
  }

  async recordFailure(data: { firebase_uid: string; ip: string | null }): Promise<void> {
    this.failures.push({ ...data, created_at: NOW })
  }
}

let repo: FakeClaimRepository
let service: ClaimService

beforeAll(() => {
  process.env.DATABASE_URL = 'postgres://dummy'
  process.env.FIREBASE_PROJECT_ID = 'kasbon-uji'
  process.env.INVITE_CODE = INVITE
})

const setup = () => {
  repo = new FakeClaimRepository()
  service = new ClaimService(repo, () => NOW)
  return { repo, service }
}

const body = { invite_code: INVITE, nama: 'Uji A', nomor_wa: '08123456789' }

describe('ClaimService', () => {
  it('membuat akun baru dengan user_id = id saat kode benar', async () => {
    const { repo } = setup()
    const profile = await service.claim(body, { firebaseUid: 'uid-a', email: 'A@Example.com' }, ctx())
    expect(profile).toMatchObject({
      id: profile.user_id,
      nama: 'Uji A',
      email: 'A@Example.com',
      nomor_wa: '08123456789',
    })
    expect(repo.failures).toHaveLength(0)
    expect(await service.me(profile.id)).toEqual(profile)
  })

  it('idempoten bila uid sudah klaim, meski kode salah', async () => {
    const { repo } = setup()
    const first = await service.claim(body, { firebaseUid: 'uid-a', email: 'a@example.com' }, ctx())
    const again = await service.claim(
      { ...body, invite_code: 'salah' },
      { firebaseUid: 'uid-a', email: 'a@example.com' },
      ctx(),
    )
    expect(again).toEqual(first)
    expect(repo.failures).toHaveLength(0)
  })

  it('menolak token tanpa email dengan 400 EMAIL_TIDAK_ADA', async () => {
    const { repo } = setup()
    await expect(service.claim(body, { firebaseUid: 'uid-a' }, ctx())).rejects.toMatchObject({
      status: 400,
      code: 'EMAIL_TIDAK_ADA',
    })
    expect(repo.users.size).toBe(0)
    expect(repo.failures).toHaveLength(0)
  })

  it('menolak kode salah dengan 403 KODE_UNDANGAN_SALAH dan mencatat attempt', async () => {
    const { repo } = setup()
    await expect(
      service.claim(
        { ...body, invite_code: 'salah' },
        { firebaseUid: 'uid-a', email: 'a@example.com' },
        ctx(),
      ),
    ).rejects.toMatchObject({ status: 403, code: 'KODE_UNDANGAN_SALAH' })
    expect(repo.failures).toEqual([{ firebase_uid: 'uid-a', ip: IP, created_at: NOW }])
  })

  it('membatasi 5 kegagalan per uid per 15 menit', async () => {
    setup()
    for (let i = 0; i < 5; i += 1) {
      await expect(
        service.claim(
          { ...body, invite_code: 'salah' },
          { firebaseUid: 'uid-a', email: 'a@example.com' },
          ctx(`203.0.113.${10 + i}`),
        ),
      ).rejects.toMatchObject({ status: 403, code: 'KODE_UNDANGAN_SALAH' })
    }
    await expect(
      service.claim(body, { firebaseUid: 'uid-a', email: 'a@example.com' }, ctx('203.0.113.99')),
    ).rejects.toMatchObject({ status: 429, code: 'RATE_LIMITED' })
  })

  it('membatasi 10 kegagalan per IP lintas uid berbeda per 15 menit', async () => {
    setup()
    for (let i = 0; i < 10; i += 1) {
      await expect(
        service.claim(
          { ...body, invite_code: 'salah' },
          { firebaseUid: `uid-${i}`, email: `u${i}@example.com` },
          ctx(IP),
        ),
      ).rejects.toMatchObject({ status: 403, code: 'KODE_UNDANGAN_SALAH' })
    }
    await expect(
      service.claim(body, { firebaseUid: 'uid-baru', email: 'baru@example.com' }, ctx(IP)),
    ).rejects.toMatchObject({ status: 429, code: 'RATE_LIMITED' })
  })
})
