import { SignJWT, jwtVerify } from 'jose'

import { getEnv } from '../config/env.js'
import { AppError } from './errors.js'

const encoder = new TextEncoder()
const ACCESS_TTL_SECONDS = 15 * 60

export async function signAccessToken(userId: string): Promise<string> {
  const issuedAt = Math.floor(Date.now() / 1000)
  return new SignJWT({})
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(userId)
    .setIssuedAt(issuedAt)
    .setExpirationTime(issuedAt + ACCESS_TTL_SECONDS)
    .sign(encoder.encode(getEnv().JWT_ACCESS_SECRET))
}

export async function verifyAccessToken(token: string): Promise<string> {
  try {
    const { payload } = await jwtVerify(
      token,
      encoder.encode(getEnv().JWT_ACCESS_SECRET),
      { algorithms: ['HS256'] },
    )
    if (!payload.sub) throw new Error('missing sub')
    return payload.sub
  } catch {
    throw new AppError(401, 'UNAUTHORIZED', 'Token akses tidak valid atau kedaluwarsa')
  }
}
