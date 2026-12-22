import { z } from 'zod'

import { AppError } from '../utils/errors.js'

const EnvSchema = z.object({
  DATABASE_URL: z.string().min(1, 'DATABASE_URL wajib diisi'),
  FIREBASE_PROJECT_ID: z.string().min(1, 'FIREBASE_PROJECT_ID wajib diisi'),
  INVITE_CODE: z.string().min(16, 'INVITE_CODE minimal 16 karakter'),
})

export type Env = z.infer<typeof EnvSchema>

let cached: Env | undefined

export function getEnv(): Env {
  if (cached) return cached
  const parsed = EnvSchema.safeParse(process.env)
  if (!parsed.success) {
    const detail = parsed.error.issues.map((issue) => issue.message).join('; ')
    throw new AppError(500, 'ENV_INVALID', `Konfigurasi server tidak valid: ${detail}`)
  }
  cached = parsed.data
  return cached
}

export function validateEnv(): void {
  getEnv()
}
