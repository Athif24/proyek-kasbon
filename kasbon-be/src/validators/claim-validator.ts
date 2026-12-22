import { z } from 'zod'

export const claimSchema = z
  .object({
    invite_code: z.string().min(1),
    nama: z.string().trim().min(1).max(100),
    nomor_wa: z.string().trim().max(20).nullish(),
  })
  .strict()
