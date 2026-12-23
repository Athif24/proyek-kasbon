import { z } from 'zod'

export const profileSchema = z
  .object({
    nama: z.string().trim().min(1).max(100),
    nomor_wa: z.string().trim().max(20).nullish(),
  })
  .strict()
