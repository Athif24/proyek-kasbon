import { Hono } from 'hono'

import type { AuthContext, AuthVariables } from '../middleware/auth-middleware.js'
import type { ClaimService } from '../services/claim-service.js'
import { readJson } from '../utils/http.js'

type Handler = (c: AuthContext, next: () => Promise<void>) => Promise<void>

export function createAuthRoutes(service: ClaimService, requireFirebaseAuth: Handler) {
  const routes = new Hono<{ Variables: AuthVariables }>()

  routes.post('/claim', requireFirebaseAuth, async (c) => {
    const body = await readJson(c)
    return c.json(
      await service.claim(
        body,
        { firebaseUid: c.get('firebaseUid'), email: c.get('email') },
        c,
      ),
    )
  })

  return routes
}
