import { createHash, randomUUID, timingSafeEqual } from 'node:crypto'

export function newId(): string {
  return randomUUID()
}

export function constantTimeEqual(left: string, right: string): boolean {
  const a = createHash('sha256').update(left, 'utf8').digest()
  const b = createHash('sha256').update(right, 'utf8').digest()
  return timingSafeEqual(a, b)
}
