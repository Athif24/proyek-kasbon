import { Hono } from 'hono'
import { bodyLimit } from 'hono/body-limit'

import { profileRepository, syncRepository } from './db/repositories.js'
import {
  createAuthMiddleware,
  type AuthMiddlewareOptions,
  type AuthVariables,
} from './middleware/auth-middleware.js'
import { notFound, onError } from './middleware/error-middleware.js'
import { createAuthRoutes } from './routes/auth.js'
import { createMeRoutes } from './routes/me.js'
import { createSyncRoutes } from './routes/sync.js'
import { ProfileService } from './services/profile-service.js'
import { SyncService } from './services/sync-service.js'

export interface AppDependencies {
  profileService?: ProfileService
  syncService?: SyncService
  authMiddleware?: AuthMiddlewareOptions
}

export function createApp(dependencies: AppDependencies = {}) {
  const profileService = dependencies.profileService ?? new ProfileService(profileRepository)
  const syncService = dependencies.syncService ?? new SyncService(syncRepository)
  const { requireFirebaseAuth, requireClaimedUser } = createAuthMiddleware(
    dependencies.authMiddleware,
  )
  const app = new Hono<{ Variables: AuthVariables }>()

  app.use(
    '*',
    bodyLimit({
      maxSize: 1024 * 1024,
      onError: (c) =>
        c.json(
          { error: { code: 'BODY_TOO_LARGE', message: 'Ukuran body maksimal 1 MB' } },
          413,
        ),
    }),
  )
  app.onError(onError)
  app.notFound(notFound)

  app.get('/health', (c) => c.json({ status: 'ok' }))
  app.route('/auth', createAuthRoutes(profileService, requireFirebaseAuth))
  app.route('/me', createMeRoutes(profileService, requireClaimedUser))
  app.route('/sync', createSyncRoutes(syncService, requireClaimedUser))

  return app
}

export const app = createApp()

export default app
