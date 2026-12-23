import { Hono } from 'hono'

import type { AuthContext, AuthVariables } from '../middleware/auth-middleware.js'
import type { ProfileService } from '../services/profile-service.js'
import { readJson } from '../utils/http.js'

type Handler = (c: AuthContext, next: () => Promise<void>) => Promise<void>

export function createAuthRoutes(service: ProfileService, requireFirebaseAuth: Handler) {
  const routes = new Hono<{ Variables: AuthVariables }>()

  routes.post('/profile', requireFirebaseAuth, async (c) => {
    const body = await readJson(c)
    return c.json(
      await service.createProfile(body, {
        firebaseUid: c.get('firebaseUid'),
        email: c.get('email'),
      }),
    )
  })

  return routes
}
