import { describe, expect, it } from 'vitest'

import { decodeCursor, encodeCursor, parseDateOnly } from './time.js'

describe('time utility', () => {
  it('memvalidasi tanggal kalender', () => {
    expect(parseDateOnly('2024-02-29').toISOString().slice(0, 10)).toBe('2024-02-29')
    expect(() => parseDateOnly('2026-02-29')).toThrow()
    expect(() => parseDateOnly('2026-13-01')).toThrow()
  })

  it('mengencode dan mendecode kursor lengkap dengan entity', () => {
    const cursor = {
      synced_at: new Date('2026-01-02T03:04:05.123Z'),
      id: 'id-abc',
      entity: 'payments',
    }
    expect(decodeCursor(encodeCursor(cursor))).toEqual(cursor)
    expect(() => decodeCursor('bukan-kursor')).toThrow()
  })

  it('menerima kursor lama tanpa entity', () => {
    const raw = Buffer.from(
      JSON.stringify({ synced_at: '2026-01-02T03:04:05.123Z', id: 'id-lama' }),
      'utf8',
    ).toString('base64url')
    expect(decodeCursor(raw).entity).toBe('')
  })
})
