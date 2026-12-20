import { Hono } from 'hono'

import { authRepository } from '../db/repositories.js'
import { requireAuth, type AuthVariables } from '../middleware/auth-middleware.js'
import { AuthService } from '../services/auth-service.js'

export function createMeRoutes(service: AuthService) {
  const routes = new Hono<{ Variables: AuthVariables }>()

  routes.get('/', requireAuth, async (c) => {
    return c.json(await service.me(c.get('userId')))
  })

  return routes
}

export const meRoutes = createMeRoutes(new AuthService(authRepository))
