import type { Context } from 'hono'

const IP_PATTERN = /^[0-9a-fA-F:.]{1,45}$/

/**
 * Memakai header yang diset platform. `x-real-ip` lebih dipercaya;
 * `x-forwarded-for` dibaca dari elemen terakhir (hop platform), bukan elemen
 * pertama yang bisa diset klien. Mengembalikan null bila tidak ada nilai sah.
 */
export function clientIp(c: Context): string | null {
  const real = c.req.header('x-real-ip')?.trim()
  if (real && IP_PATTERN.test(real)) return real

  const forwarded = c.req.header('x-forwarded-for')
  if (forwarded) {
    const parts = forwarded
      .split(',')
      .map((part) => part.trim())
      .filter(Boolean)
    const last = parts[parts.length - 1]
    if (last && IP_PATTERN.test(last)) return last
  }
  return null
}
