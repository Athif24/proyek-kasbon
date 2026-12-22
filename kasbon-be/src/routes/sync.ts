import { Hono } from 'hono'

import type { AuthContext, AuthVariables } from '../middleware/auth-middleware.js'
import type { SyncService } from '../services/sync-service.js'
import { readJson } from '../utils/http.js'

type Handler = (c: AuthContext, next: () => Promise<void>) => Promise<void>

export function createSyncRoutes(service: SyncService, requireClaimedUser: Handler) {
  const routes = new Hono<{ Variables: AuthVariables }>()

  routes.post('/push', requireClaimedUser, async (c) => {
    return c.json(await service.push(c.get('userId'), await readJson(c)))
  })

  routes.get('/pull', requireClaimedUser, async (c) => {
    return c.json(await service.pull(c.get('userId'), c.req.query()))
  })

  return routes
}
