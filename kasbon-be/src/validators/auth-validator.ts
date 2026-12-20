import { z } from 'zod'

const password = z.string().refine(
  (value) => {
    const bytes = Buffer.byteLength(value, 'utf8')
    return bytes >= 8 && bytes <= 72
  },
  { message: 'Password harus 8-72 byte' },
)

const email = z.string().trim().toLowerCase().email().max(254)
const nomorWa = z.string().trim().max(20).nullish()

export const registerSchema = z
  .object({
    nama: z.string().trim().min(1).max(100),
    email,
    password,
    invite_code: z.string().min(1),
    nomor_wa: nomorWa,
  })
  .strict()

export const loginSchema = z
  .object({
    email,
    password: z.string().min(1),
  })
  .strict()

export const refreshSchema = z
  .object({ refresh_token: z.string().min(1) })
  .strict()

export const adminResetSchema = z.object({ email }).strict()
