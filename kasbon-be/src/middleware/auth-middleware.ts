import type { Context, Next } from 'hono'

import { profileRepository } from '../db/repositories.js'
import { forbidden, unauthorized } from '../utils/errors.js'
import {
  verifyFirebaseIdToken,
  type FirebaseIdentity,
} from '../utils/firebase-token.js'

export type AuthVariables = {
  firebaseUid: string
  email?: string
  userId: string
}
export type AuthContext = Context<{ Variables: AuthVariables }>

export interface AuthMiddlewareOptions {
  verifyToken?: (token: string) => Promise<FirebaseIdentity>
  findUserIdByFirebaseUid?: (firebaseUid: string) => Promise<string | null>
}

type Handler = (c: AuthContext, next: Next) => Promise<void>

export function createAuthMiddleware(options: AuthMiddlewareOptions = {}): {
  requireFirebaseAuth: Handler
  requireClaimedUser: Handler
} {
  const verifyToken = options.verifyToken ?? verifyFirebaseIdToken
  const findUserId =
    options.findUserIdByFirebaseUid ??
    ((firebaseUid: string) => profileRepository.findUserIdByFirebaseUid(firebaseUid))

  const requireFirebaseAuth: Handler = async (c, next) => {
    const header = c.req.header('authorization')
    if (!header?.startsWith('Bearer ')) {
      throw unauthorized('Token akses diperlukan', 'MISSING_TOKEN')
    }
    const token = header.slice('Bearer '.length).trim()
    if (!token) throw unauthorized('Token akses diperlukan', 'MISSING_TOKEN')
    const identity = await verifyToken(token)
    c.set('firebaseUid', identity.firebaseUid)
    c.set('email', identity.email)
    await next()
  }

  const requireClaimedUser: Handler = async (c, next) => {
    await requireFirebaseAuth(c, async () => {
      const userId = await findUserId(c.get('firebaseUid'))
      if (!userId) throw forbidden('Akun belum memiliki profil', 'BELUM_ADA_PROFIL')
      c.set('userId', userId)
      await next()
    })
  }

  return { requireFirebaseAuth, requireClaimedUser }
}
