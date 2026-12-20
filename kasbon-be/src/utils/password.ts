import bcrypt from 'bcryptjs'

import { badRequest } from './errors.js'

/** Diukur di mesin lokal: cost 12 ≈ 219 ms (target 150-300 ms). */
export const BCRYPT_COST = 12

const MIN_BYTES = 8
const MAX_BYTES = 72
const DUMMY_VALUE = 'timing-equalization-placeholder'

export function assertPasswordBytes(password: string): void {
  const bytes = Buffer.byteLength(password, 'utf8')
  if (bytes < MIN_BYTES || bytes > MAX_BYTES) {
    throw badRequest('Password harus 8-72 byte', 'INVALID_PASSWORD')
  }
}

export async function hashPassword(password: string): Promise<string> {
  assertPasswordBytes(password)
  return bcrypt.hash(password, BCRYPT_COST)
}

export async function verifyPassword(password: string, hash: string): Promise<boolean> {
  return bcrypt.compare(password, hash)
}

let dummyHash: string | undefined

/** Dipakai saat email tidak ditemukan agar waktu respons tidak membocorkan keberadaan akun. */
export async function compareDummyPassword(password: string): Promise<boolean> {
  if (!dummyHash) dummyHash = await bcrypt.hash(DUMMY_VALUE, BCRYPT_COST)
  return bcrypt.compare(password, dummyHash)
}
