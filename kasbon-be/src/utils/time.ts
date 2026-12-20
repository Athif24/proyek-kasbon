import { AppError, badRequest } from './errors.js'

const DATE_ONLY = /^\d{4}-\d{2}-\d{2}$/

export function parseDateOnly(value: string): Date {
  if (!DATE_ONLY.test(value)) {
    throw badRequest('Format tanggal harus YYYY-MM-DD', 'INVALID_DATE')
  }
  const [year, month, day] = value.split('-').map(Number)
  const parsed = new Date(Date.UTC(year, month - 1, day))
  if (
    parsed.getUTCFullYear() !== year ||
    parsed.getUTCMonth() !== month - 1 ||
    parsed.getUTCDate() !== day
  ) {
    throw badRequest('Tanggal kalender tidak valid', 'INVALID_DATE')
  }
  return parsed
}

export function parseDateTime(value: string): Date {
  const parsed = new Date(value)
  if (Number.isNaN(parsed.getTime())) {
    throw badRequest('Format waktu ISO-8601 tidak valid', 'INVALID_DATETIME')
  }
  return parsed
}

export function formatDateTime(value: Date): string {
  return value.toISOString()
}

export type Cursor = { synced_at: Date; id: string; entity: string }

export function initialCursor(): Cursor {
  return { synced_at: new Date(0), id: '', entity: '' }
}

export function encodeCursor(cursor: Cursor): string {
  return Buffer.from(
    JSON.stringify({
      synced_at: cursor.synced_at.toISOString(),
      id: cursor.id,
      entity: cursor.entity,
    }),
    'utf8',
  ).toString('base64url')
}

export function decodeCursor(raw: string): Cursor {
  try {
    const parsed = JSON.parse(Buffer.from(raw, 'base64url').toString('utf8')) as {
      synced_at?: string
      id?: string
      entity?: string
    }
    if (typeof parsed.synced_at !== 'string' || typeof parsed.id !== 'string') {
      throw new Error('bad shape')
    }
    return {
      synced_at: parseDateTime(parsed.synced_at),
      id: parsed.id,
      // Kursor lama belum punya entity; '' mengurut lebih awal dari nama tabel.
      entity: typeof parsed.entity === 'string' ? parsed.entity : '',
    }
  } catch (error) {
    if (error instanceof AppError) throw error
    throw badRequest('Kursor tidak valid', 'INVALID_CURSOR')
  }
}
