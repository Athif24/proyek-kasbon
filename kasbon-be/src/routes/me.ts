import { Hono } from 'hono'

import type { AuthContext, AuthVariables } from '../middleware/auth-middleware.js'
import type { ProfileService } from '../services/profile-service.js'

type Handler = (c: AuthContext, next: () => Promise<void>) => Promise<void>

export function createMeRoutes(service: ProfileService, requireClaimedUser: Handler) {
  const routes = new Hono<{ Variables: AuthVariables }>()

  routes.get('/', requireClaimedUser, async (c) => {
    return c.json(await service.me(c.get('userId')))
  })

  return routes
}
