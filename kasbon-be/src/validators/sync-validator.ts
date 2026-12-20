import { z } from 'zod'

import { parseDateOnly, parseDateTime } from '../utils/time.js'

const isValidDateOnly = (value: string): boolean => {
  try {
    parseDateOnly(value)
    return true
  } catch {
    return false
  }
}

const isValidDateTime = (value: string): boolean => {
  try {
    parseDateTime(value)
    return true
  } catch {
    return false
  }
}

const dateOnly = z.string().refine(isValidDateOnly, { message: 'Tanggal tidak valid' })
const dateTime = z.string().refine(isValidDateTime, { message: 'Waktu ISO-8601 tidak valid' })
const nullableDateTime = dateTime.nullish()

export const debtSyncSchema = z
  .object({
    id: z.string().uuid(),
    arah: z.enum(['hutang_saya', 'piutang']),
    nama: z.string().trim().min(1).max(100),
    nomor_wa: z.string().trim().max(20).nullish(),
    nominal_total: z.number().int().nonnegative(),
    tanggal_pinjam: dateOnly,
    jatuh_tempo: dateOnly,
    catatan: z.string().max(1000).nullish(),
    pengingat_h3: z.boolean(),
    pengingat_h1: z.boolean(),
    pengingat_h0: z.boolean(),
    created_at: dateTime,
    updated_at: dateTime,
    deleted_at: nullableDateTime,
  })
  .strict()

export const paymentSyncSchema = z
  .object({
    id: z.string().uuid(),
    debt_id: z.string().uuid(),
    nominal: z.number().int().positive(),
    tanggal: dateOnly,
    created_at: dateTime,
    updated_at: dateTime,
    deleted_at: nullableDateTime,
  })
  .strict()

export const pushSchema = z
  .object({
    debts: z.array(z.unknown()).max(500).default([]),
    payments: z.array(z.unknown()).max(500).default([]),
  })
  .strict()
  .refine((value) => value.debts.length + value.payments.length <= 500, {
    message: 'Total baris push maksimal 500',
  })

export const pullQuerySchema = z
  .object({
    cursor: z.string().min(1).optional(),
    limit: z.coerce.number().int().min(1).max(500).default(200),
  })
  .strict()
