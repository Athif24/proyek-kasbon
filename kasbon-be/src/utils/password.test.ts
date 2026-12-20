import { describe, expect, it } from 'vitest'

import {
  BCRYPT_COST,
  assertPasswordBytes,
  compareDummyPassword,
  hashPassword,
  verifyPassword,
} from './password.js'

describe('password utility', () => {
  it('memakai cost hasil benchmark lokal', () => {
    expect(BCRYPT_COST).toBe(12)
  })

  it('menghasilkan hash dan memverifikasi password', async () => {
    const hash = await hashPassword('password-valid')
    expect(hash).not.toContain('password-valid')
    expect(await verifyPassword('password-valid', hash)).toBe(true)
    expect(await verifyPassword('password-salah', hash)).toBe(false)
  })

  it('menyediakan perbandingan bcrypt tiruan untuk email yang tidak ditemukan', async () => {
    expect(await compareDummyPassword('password-uji')).toBe(false)
    expect(await compareDummyPassword('password-uji')).toBe(false)
  })

  it('menolak password di luar 8-72 byte', () => {
    expect(() => assertPasswordBytes('pendek')).toThrow()
    expect(() => assertPasswordBytes('a'.repeat(73))).toThrow()
    expect(() => assertPasswordBytes('a'.repeat(8))).not.toThrow()
  })
})
