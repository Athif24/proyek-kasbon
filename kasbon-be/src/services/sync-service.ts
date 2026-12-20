import {
  decodeCursor,
  encodeCursor,
  formatDateTime,
  initialCursor,
  parseDateTime,
  type Cursor,
} from '../utils/time.js'
import {
  debtSyncSchema,
  paymentSyncSchema,
  pullQuerySchema,
  pushSchema,
} from '../validators/sync-validator.js'

export interface DebtRecord {
  id: string
  arah: 'hutang_saya' | 'piutang'
  nama: string
  nomor_wa: string | null
  nominal_total: number
  tanggal_pinjam: string
  jatuh_tempo: string
  catatan: string | null
  pengingat_h3: boolean
  pengingat_h1: boolean
  pengingat_h0: boolean
  created_at: Date
  updated_at: Date
  deleted_at: Date | null
}

export interface PaymentRecord {
  id: string
  debt_id: string
  nominal: number
  tanggal: string
  created_at: Date
  updated_at: Date
  deleted_at: Date | null
}

export type SkipReason = 'not_newer' | 'not_allowed'

export interface SkippedRow {
  entity: 'debts' | 'payments'
  id: string
  reason: SkipReason
}

export interface PushOutcome {
  acceptedDebts: string[]
  acceptedPayments: string[]
  skipped: SkippedRow[]
}

export interface PullRow extends Record<string, unknown> {
  entity: 'debts' | 'payments'
  id: string
  synced_at: Date | string
  payload: Record<string, unknown> | string
}

export interface SyncRepository {
  push(userId: string, debts: DebtRecord[], payments: PaymentRecord[]): Promise<PushOutcome>
  pull(
    userId: string,
    cursor: Cursor,
    limit: number,
  ): Promise<{ rows: PullRow[]; hasMore: boolean }>
}

/** Baris dengan waktu di depan server lebih dari ini ditolak. */
export const FUTURE_TOLERANCE_MS = 10 * 60 * 1000
const INVALID_REASON = 'invalid_payload'
const FUTURE_REASON = 'timestamp_in_future'

const isTooFarInFuture = (value: Date, now: number): boolean =>
  value.getTime() > now + FUTURE_TOLERANCE_MS

export class SyncService {
  constructor(private readonly repo: SyncRepository) {}

  async push(userId: string, body: unknown) {
    const input = pushSchema.parse(body)
    const now = Date.now()
    const debts: DebtRecord[] = []
    const payments: PaymentRecord[] = []
    const rejected: Array<{ entity: 'debts' | 'payments'; id: string | null; reason: string }> = []

    for (const raw of input.debts) {
      const parsed = debtSyncSchema.safeParse(raw)
      if (!parsed.success) {
        rejected.push({
          entity: 'debts',
          id: typeof raw === 'object' && raw !== null && 'id' in raw && typeof raw.id === 'string'
            ? raw.id
            : null,
          reason: INVALID_REASON,
        })
        continue
      }
      const value = parsed.data
      const createdAt = parseDateTime(value.created_at)
      const updatedAt = parseDateTime(value.updated_at)
      if (isTooFarInFuture(createdAt, now) || isTooFarInFuture(updatedAt, now)) {
        rejected.push({ entity: 'debts', id: value.id, reason: FUTURE_REASON })
        continue
      }
      debts.push({
        ...value,
        nomor_wa: value.nomor_wa ?? null,
        catatan: value.catatan ?? null,
        deleted_at: value.deleted_at ? parseDateTime(value.deleted_at) : null,
        created_at: createdAt,
        updated_at: updatedAt,
      })
    }

    for (const raw of input.payments) {
      const parsed = paymentSyncSchema.safeParse(raw)
      if (!parsed.success) {
        rejected.push({
          entity: 'payments',
          id: typeof raw === 'object' && raw !== null && 'id' in raw && typeof raw.id === 'string'
            ? raw.id
            : null,
          reason: INVALID_REASON,
        })
        continue
      }
      const value = parsed.data
      const createdAt = parseDateTime(value.created_at)
      const updatedAt = parseDateTime(value.updated_at)
      if (isTooFarInFuture(createdAt, now) || isTooFarInFuture(updatedAt, now)) {
        rejected.push({ entity: 'payments', id: value.id, reason: FUTURE_REASON })
        continue
      }
      payments.push({
        ...value,
        deleted_at: value.deleted_at ? parseDateTime(value.deleted_at) : null,
        created_at: createdAt,
        updated_at: updatedAt,
      })
    }

    const outcome = await this.repo.push(userId, debts, payments)
    return {
      server_time: formatDateTime(new Date()),
      accepted: { debts: outcome.acceptedDebts, payments: outcome.acceptedPayments },
      skipped: outcome.skipped,
      rejected,
    }
  }

  async pull(userId: string, query: unknown) {
    const parsed = pullQuerySchema.parse(query)
    const cursor = parsed.cursor ? decodeCursor(parsed.cursor) : initialCursor()
    const result = await this.repo.pull(userId, cursor, parsed.limit)
    const debts: Record<string, unknown>[] = []
    const payments: Record<string, unknown>[] = []

    for (const row of result.rows) {
      const payload =
        typeof row.payload === 'string'
          ? (JSON.parse(row.payload) as Record<string, unknown>)
          : row.payload
      const syncedAt = formatDateTime(new Date(row.synced_at))
      if (row.entity === 'debts') {
        debts.push({
          id: row.id,
          arah: payload.arah,
          nama: payload.nama,
          nomor_wa: payload.nomor_wa ?? null,
          nominal_total: payload.nominal_total,
          tanggal_pinjam: payload.tanggal_pinjam,
          jatuh_tempo: payload.jatuh_tempo,
          catatan: payload.catatan ?? null,
          pengingat_h3: payload.pengingat_h3,
          pengingat_h1: payload.pengingat_h1,
          pengingat_h0: payload.pengingat_h0,
          created_at: payload.created_at,
          updated_at: payload.updated_at,
          deleted_at: payload.deleted_at ?? null,
          synced_at: syncedAt,
        })
      } else {
        payments.push({
          id: row.id,
          debt_id: payload.debt_id,
          nominal: payload.nominal,
          tanggal: payload.tanggal,
          created_at: payload.created_at,
          updated_at: payload.updated_at,
          deleted_at: payload.deleted_at ?? null,
          synced_at: syncedAt,
        })
      }
    }

    const last = result.rows[result.rows.length - 1]
    const nextCursor: Cursor = last
      ? { synced_at: new Date(last.synced_at), id: last.id, entity: last.entity }
      : cursor
    return {
      server_time: formatDateTime(new Date()),
      debts,
      payments,
      next_cursor: encodeCursor(nextCursor),
      has_more: result.hasMore,
    }
  }
}
