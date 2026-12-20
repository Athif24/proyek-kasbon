import { Hono } from 'hono'

import { syncRepository } from '../db/repositories.js'
import { requireAuth, type AuthVariables } from '../middleware/auth-middleware.js'
import { SyncService } from '../services/sync-service.js'
import { readJson } from '../utils/http.js'

export function createSyncRoutes(service: SyncService) {
  const routes = new Hono<{ Variables: AuthVariables }>()

  routes.post('/push', requireAuth, async (c) => {
    return c.json(await service.push(c.get('userId'), await readJson(c)))
  })

  routes.get('/pull', requireAuth, async (c) => {
    return c.json(await service.pull(c.get('userId'), c.req.query()))
  })

  return routes
}

export const syncRoutes = createSyncRoutes(new SyncService(syncRepository))
