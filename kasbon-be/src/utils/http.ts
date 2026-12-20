import type { Context } from 'hono'

import { badRequest } from './errors.js'

export async function readJson(c: Context): Promise<unknown> {
  try {
    return await c.req.json()
  } catch {
    throw badRequest('Body JSON tidak valid', 'INVALID_JSON')
  }
}
