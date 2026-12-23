import { beforeAll, describe, expect, it } from 'vitest'

import type { ProfileRepository, ProfileUser } from './profile-service.js'
import { ProfileService } from './profile-service.js'
import { newId } from '../utils/token.js'

beforeAll(() => {
  process.env.DATABASE_URL = 'postgres://dummy'
  process.env.FIREBASE_PROJECT_ID = 'kasbon-uji'
})

class FakeProfileRepository implements ProfileRepository {
  users = new Map<string, ProfileUser>()

  async findUserIdByFirebaseUid(firebaseUid: string): Promise<string | null> {
    for (const user of this.users.values()) {
      if (user.firebase_uid === firebaseUid) return user.id
    }
    return null
  }

  async findUserByFirebaseUid(firebaseUid: string): Promise<ProfileUser | null> {
    return [...this.users.values()].find((u) => u.firebase_uid === firebaseUid) ?? null
  }

  async findUserById(id: string): Promise<ProfileUser | null> {
    return this.users.get(id) ?? null
  }

  async createUser(data: {
    firebase_uid: string
    nama: string
    email: string
    nomor_wa: string | null
  }): Promise<ProfileUser> {
    const id = newId()
    const user: ProfileUser = { id, user_id: id, ...data }
    this.users.set(id, user)
    return user
  }
}

const setup = () => {
  const repo = new FakeProfileRepository()
  const service = new ProfileService(repo)
  return { repo, service }
}

const body = { nama: 'Uji A', nomor_wa: '08123456789' }

describe('ProfileService', () => {
  it('membuat profil baru dengan user_id = id', async () => {
    const { service } = setup()
    const profile = await service.createProfile(body, { firebaseUid: 'uid-a', email: 'A@Example.com' })
    expect(profile).toMatchObject({
      id: profile.user_id,
      nama: 'Uji A',
      email: 'A@Example.com',
      nomor_wa: '08123456789',
    })
    expect(await service.me(profile.id)).toEqual(profile)
  })

  it('idempoten bila uid sudah punya profil', async () => {
    const { repo, service } = setup()
    const first = await service.createProfile(body, { firebaseUid: 'uid-a', email: 'a@example.com' })
    const again = await service.createProfile(
      { nama: 'Nama Berbeda', nomor_wa: null },
      { firebaseUid: 'uid-a', email: 'a@example.com' },
    )
    expect(again).toEqual(first)
    expect(repo.users.size).toBe(1)
  })

  it('menolak token tanpa email dengan 400 EMAIL_TIDAK_ADA', async () => {
    const { repo, service } = setup()
    await expect(service.createProfile(body, { firebaseUid: 'uid-a' })).rejects.toMatchObject({
      status: 400,
      code: 'EMAIL_TIDAK_ADA',
    })
    expect(repo.users.size).toBe(0)
  })
})
