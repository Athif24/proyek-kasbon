import { Hono } from 'hono'

import { authRepository } from '../db/repositories.js'
import { AuthService } from '../services/auth-service.js'
import { readJson } from '../utils/http.js'
import {
  adminResetSchema,
  loginSchema,
  refreshSchema,
  registerSchema,
} from '../validators/auth-validator.js'

export function createAuthRoutes(service: AuthService) {
  const routes = new Hono()

  routes.post('/register', async (c) => {
    const body = registerSchema.parse(await readJson(c))
    return c.json(await service.register(body, c), 201)
  })

  routes.post('/login', async (c) => {
    const body = loginSchema.parse(await readJson(c))
    return c.json(await service.login(body, c))
  })

  routes.post('/refresh', async (c) => {
    const body = refreshSchema.parse(await readJson(c))
    return c.json(await service.refresh(body.refresh_token))
  })

  routes.post('/logout', async (c) => {
    const body = refreshSchema.parse(await readJson(c))
    await service.logout(body.refresh_token)
    return c.json({ status: 'ok' })
  })

  routes.post('/admin-reset', async (c) => {
    const body = adminResetSchema.parse(await readJson(c))
    return c.json(await service.adminReset(body.email, c))
  })

  return routes
}

export const authRoutes = createAuthRoutes(new AuthService(authRepository))
