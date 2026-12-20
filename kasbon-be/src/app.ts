import { Hono } from 'hono'
import { bodyLimit } from 'hono/body-limit'

import { authRepository, syncRepository } from './db/repositories.js'
import { notFound, onError } from './middleware/error-middleware.js'
import type { AuthVariables } from './middleware/auth-middleware.js'
import { createAuthRoutes } from './routes/auth.js'
import { createMeRoutes } from './routes/me.js'
import { createSyncRoutes } from './routes/sync.js'
import { AuthService } from './services/auth-service.js'
import { SyncService } from './services/sync-service.js'

export interface AppDependencies {
  authService?: AuthService
  syncService?: SyncService
}

export function createApp(dependencies: AppDependencies = {}) {
  const authService = dependencies.authService ?? new AuthService(authRepository)
  const syncService = dependencies.syncService ?? new SyncService(syncRepository)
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
  app.route('/auth', createAuthRoutes(authService))
  app.route('/me', createMeRoutes(authService))
  app.route('/sync', createSyncRoutes(syncService))

  return app
}

export const app = createApp()

export default app
