import { badRequest, unauthorized } from '../utils/errors.js'
import { newId } from '../utils/token.js'
import { profileSchema } from '../validators/profile-validator.js'

export interface ProfileUser {
  id: string
  user_id: string
  firebase_uid: string
  nama: string
  email: string
  nomor_wa: string | null
}

export interface ProfileRepository {
  findUserIdByFirebaseUid(firebaseUid: string): Promise<string | null>
  findUserByFirebaseUid(firebaseUid: string): Promise<ProfileUser | null>
  findUserById(id: string): Promise<ProfileUser | null>
  createUser(data: {
    firebase_uid: string
    nama: string
    email: string
    nomor_wa: string | null
  }): Promise<ProfileUser>
}

export class ProfileService {
  constructor(private readonly repo: ProfileRepository) {}

  async createProfile(input: unknown, identity: { firebaseUid: string; email?: string }) {
    const body = profileSchema.parse(input)
    if (!identity.email) {
      throw badRequest('Token tidak memiliki klaim email', 'EMAIL_TIDAK_ADA')
    }

    const existing = await this.repo.findUserByFirebaseUid(identity.firebaseUid)
    if (existing) return this.profile(existing)

    let created: ProfileUser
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

  private profile(user: ProfileUser) {
    return {
      id: user.id,
      user_id: user.user_id,
      nama: user.nama,
      email: user.email,
      nomor_wa: user.nomor_wa,
    }
  }
}
