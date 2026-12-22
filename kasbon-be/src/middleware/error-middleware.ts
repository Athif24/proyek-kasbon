import type { Context } from 'hono'
import { ZodError } from 'zod'

import { AppError } from '../utils/errors.js'

type ErrorStatus = 400 | 401 | 403 | 404 | 409 | 413 | 429 | 500 | 503

export function onError(error: Error, c: Context) {
  if (error instanceof AppError) {
    return c.json(
      { error: { code: error.code, message: error.message } },
      error.status as ErrorStatus,
    )
  }
  if (error instanceof ZodError) {
    return c.json(
      { error: { code: 'VALIDATION_ERROR', message: 'Data yang dikirim tidak valid' } },
      400,
    )
  }
  if ('code' in error && error.code === '23505') {
    return c.json(
      { error: { code: 'CONFLICT', message: 'Data sudah terdaftar' } },
      409,
    )
  }
  return c.json(
    { error: { code: 'INTERNAL_ERROR', message: 'Terjadi kesalahan pada server' } },
    500,
  )
}

export function notFound(c: Context) {
  return c.json({ error: { code: 'NOT_FOUND', message: 'Endpoint tidak ditemukan' } }, 404)
}
