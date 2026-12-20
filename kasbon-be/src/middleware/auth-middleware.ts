import type { Context, Next } from 'hono'

import { unauthorized } from '../utils/errors.js'
import { verifyAccessToken } from '../utils/jwt.js'

export type AuthVariables = { userId: string }
export type AuthContext = Context<{ Variables: AuthVariables }>

export async function requireAuth(c: AuthContext, next: Next): Promise<void> {
  const header = c.req.header('authorization')
  if (!header?.startsWith('Bearer ')) {
    throw unauthorized('Token akses diperlukan', 'MISSING_TOKEN')
  }
  const token = header.slice('Bearer '.length).trim()
  c.set('userId', await verifyAccessToken(token))
  await next()
}
